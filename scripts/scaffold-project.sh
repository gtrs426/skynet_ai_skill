#!/bin/bash
# Skynet Project Scaffolding Script
# Usage: ./scaffold-project.sh <project-name> [options]

set -e

PROJECT_NAME=$1
WITH_LOGIN=${2:-no}
WITH_DB=${3:-no}

if [ -z "$PROJECT_NAME" ]; then
    echo "Usage: $0 <project-name> [--with-login] [--with-db]"
    exit 1
fi

echo "Creating Skynet project: $PROJECT_NAME"

# Create directory structure
mkdir -p "$PROJECT_NAME"/{service,proto,lualib/game,scripts}

# Create config.path
cat > "$PROJECT_NAME/config.path" << 'EOF'
root = "./"
luaservice = root.."service/?.lua"
lualoader = root .. "lualib/loader.lua"
lua_path = root.."lualib/?.lua;"..root.."lualib/?/init.lua"
lua_cpath = root .. "luaclib/?.so"
snax = root.."service/?.lua"
EOF

# Create config
cat > "$PROJECT_NAME/config" << EOF
include "config.path"

-- Preload
-- preload = "./lualib/preload.lua"

thread = 8
logger = nil
logpath = "."
harbor = 0
start = "main"
bootstrap = "snlua bootstrap"

-- C service path
cpath = root.."../skynet/cservice/?.so"

-- Daemon mode (uncomment to run as daemon)
-- daemon = "./skynet.pid"
EOF

# Create main.lua
cat > "$PROJECT_NAME/main.lua" << 'EOF'
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local max_client = 64

skynet.start(function()
    skynet.error("Server start")

    -- Load protocols
    skynet.uniqueservice("protoloader")

    -- Debug console (port 8000)
    if not skynet.getenv "daemon" then
        skynet.newservice("debug_console", 8000)
    end

    -- Start watchdog (connection manager)
    local watchdog = skynet.newservice("watchdog")
    local addr, port = skynet.call(watchdog, "lua", "start", {
        port = 8888,
        maxclient = max_client,
        nodelay = true,
    })

    skynet.error("Watchdog listen on " .. addr .. ":" .. port)
    skynet.exit()
end)
EOF

# Create watchdog.lua
cat > "$PROJECT_NAME/service/watchdog.lua" << 'EOF'
local skynet = require "skynet"

local CMD = {}
local SOCKET = {}
local gate
local agent = {}

function SOCKET.open(fd, addr)
    skynet.error("New client from : " .. addr)
    agent[fd] = skynet.newservice("agent")
    skynet.call(agent[fd], "lua", "start", {
        gate = gate,
        client = fd,
        watchdog = skynet.self()
    })
end

local function close_agent(fd)
    local a = agent[fd]
    agent[fd] = nil
    if a then
        skynet.call(gate, "lua", "kick", fd)
        skynet.send(a, "lua", "disconnect")
    end
end

function SOCKET.close(fd)
    close_agent(fd)
end

function SOCKET.error(fd, msg)
    close_agent(fd)
end

function SOCKET.warning(fd, size)
    -- size K bytes haven't sent out in fd
    skynet.error(string.format("socket warning: fd=%d size=%d", fd, size))
end

function CMD.start(conf)
    gate = skynet.newservice("gate")
    return skynet.call(gate, "lua", "open", conf)
end

function CMD.close(fd)
    close_agent(fd)
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, subcmd, ...)
        if cmd == "socket" then
            local f = SOCKET[subcmd]
            f(...)
        else
            local f = assert(CMD[cmd])
            skynet.ret(skynet.pack(f(subcmd, ...)))
        end
    end)
end)
EOF

# Create agent.lua
cat > "$PROJECT_NAME/service/agent.lua" << 'EOF'
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local CMD = {}
local REQUEST = {}
local client_fd
local gate

function REQUEST:login(args)
    skynet.error("Login:", args.username)
    return { ok = true, token = "test_token" }
end

function REQUEST:logout()
    skynet.error("Logout")
    skynet.call(gate, "lua", "kick", client_fd)
    skynet.exit()
end

function CMD.start(conf)
    client_fd = conf.client
    gate = conf.gate
    skynet.call(gate, "lua", "forward", client_fd)
end

function CMD.disconnect()
    skynet.error("Agent disconnect")
    skynet.exit()
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)

    -- Register protocol handler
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
                local f = assert(REQUEST[name])
                local r = f(args)
                if response then
                    return response(r)
                end
            end
        end
    }
end)
EOF

# Create protoloader.lua
cat > "$PROJECT_NAME/service/protoloader.lua" << 'EOF'
local skynet = require "skynet"
local sprotoparser = require "sprotoparser"

local proto = {}

-- Load protocol definitions
proto.c2s = sprotoparser.parse [[
    .package {
        type 0 : integer
        session 1 : integer
    }
    login 1 {
        request {
            username 0 : string
            password 1 : string
        }
        response {
            ok 0 : boolean
            token 1 : string
        }
    }
    logout 2 {}
]]

proto.s2c = sprotoparser.parse [[
    .package {
        type 0 : integer
        session 1 : integer
    }
    heartbeat 1 {}
]]

skynet.start(function()
    skynet.register "protoloader"
end)
EOF

# Create start.sh script
cat > "$PROJECT_NAME/scripts/start.sh" << 'EOF'
#!/bin/bash
cd "$(dirname "$0")/.."
../skynet config
EOF
chmod +x "$PROJECT_NAME/scripts/start.sh"

# Create README
cat > "$PROJECT_NAME/README.md" << EOF
# $PROJECT_NAME

Skynet game server project.

## Structure

- \`config\` - Skynet configuration
- \`main.lua\` - Entry point
- \`service/\` - Game services
- \`proto/\` - Protocol definitions
- \`lualib/\` - Game libraries

## Running

\`\`\`bash
./scripts/start.sh
\`\`\`

## Debug Console

\`\`\`bash
telnet localhost 8000
\`\`\`

Commands: \`list\`, \`call\`, \`kill\`, \`stat\`, \`mem\`
EOF

echo "Project $PROJECT_NAME created successfully!"
echo ""
echo "Next steps:"
echo "  1. cd $PROJECT_NAME"
echo "  2. Edit config if needed"
echo "  3. ./scripts/start.sh"
echo "  4. telnet localhost 8000  (debug console)"
