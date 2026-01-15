#!/bin/bash
# Skynet Service Generator
# Usage: ./generate-service.sh <service-name> [pattern] [project-path]

set -e

SERVICE_NAME=$1
PATTERN=${2:-basic}
PROJECT=${3:-.}

if [ -z "$SERVICE_NAME" ]; then
    echo "Usage: $0 <service-name> [pattern] [project-path]"
    echo ""
    echo "Patterns:"
    echo "  basic       - Basic service with CMD table (default)"
    echo "  agent       - Agent service for client connections"
    echo "  database    - Database service wrapper"
    echo "  protocol    - Protocol handler service"
    exit 1
fi

SERVICE_FILE="$PROJECT/service/$SERVICE_NAME.lua"

if [ -f "$SERVICE_FILE" ]; then
    echo "Error: Service file $SERVICE_FILE already exists"
    exit 1
fi

echo "Generating service: $SERVICE_NAME (pattern: $PATTERN)"

case $PATTERN in
    agent)
        cat > "$SERVICE_FILE" << EOF
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local CMD = {}
local REQUEST = {}
local client_fd

-- REQUEST handlers (from client)
function REQUEST:command_name(args)
    skynet.error("Received command:", args)
    return { ok = true }
end

-- CMD handlers (from other services)
function CMD.start(conf)
    client_fd = conf.client
    skynet.error("Agent started for client:", client_fd)
end

function CMD.disconnect()
    skynet.error("Agent disconnecting")
    skynet.exit()
end

function CMD.kick(reason)
    skynet.error("Agent kicked:", reason)
    skynet.exit()
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)

    -- Register client protocol handler
    local proto = sprotoloader.load(1)
    skynet.register_protocol {
        name = "client",
        id = skynet.PTYPE_CLIENT,
        unpack = function(msg, sz)
            return proto:decode(msg, sz), sz
        end,
        dispatch = function(fd, msg, sz)
            local type, name, args, response = proto:dispatch(msg, sz)
            if type == "REQUEST" then
                local f = assert(REQUEST[name], "Unknown request: " .. name)
                local r = f(args)
                if response then
                    return response(r)
                end
            end
        end
    }

    skynet.error("$SERVICE_NAME agent started")
end)
EOF
        ;;

    database)
        cat > "$SERVICE_FILE" << EOF
local skynet = require "skynet"
local mysql = require "skynet.db.mysql"

local db
local CMD = {}

function CMD.connect(conf)
    db = mysql.connect({
        host = conf.host or "127.0.0.1",
        port = conf.port or 3306,
        database = conf.database,
        user = conf.user,
        password = conf.password,
        charset = "utf8mb4",
        max_packet_size = 1024 * 1024
    })
    skynet.error("Database connected")
    return true
end

function CMD.query(sql)
    return db:query(sql)
end

function CMD.execute(stmt, ...)
    return db:execute(stmt, ...)
end

function CMD.close()
    if db then
        db:close()
        db = nil
    end
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("$SERVICE_NAME database service started")
end)
EOF
        ;;

    protocol)
        cat > "$SERVICE_FILE" << EOF
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local CMD = {}

function CMD.load_protos()
    -- Load protocol definitions
    local c2s = require "proto.c2s"
    local s2c = require "proto.s2c"

    sprotoloader.save(1, c2s)
    sprotoloader.save(2, s2c)

    skynet.error("Protocols loaded")
    return true
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("$SERVICE_NAME protocol service started")
end)
EOF
        ;;

    basic|*)
        cat > "$SERVICE_FILE" << EOF
local skynet = require "skynet"

local CMD = {}

function CMD.command_name(args)
    skynet.error("Command received:", args)
    -- Your logic here
    return result
end

function CMD.ping()
    return "pong"
end

function CMD.get_info()
    return {
        service = "$SERVICE_NAME",
        status = "running"
    }
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd], "Unknown command: " .. cmd)
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("$SERVICE_NAME service started")
end)
EOF
        ;;
esac

echo "Service created: $SERVICE_FILE"
echo ""
echo "To use this service:"
echo "  1. Implement command handlers in CMD table"
echo "  2. Launch from other services: skynet.newservice(\"$SERVICE_NAME\")"
echo "  3. Call commands: skynet.call(addr, \"lua\", \"command_name\", args)"
