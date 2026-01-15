#!/bin/bash
# Skynet Database Configuration Script
# Usage: ./setup-database.sh <db-type> [project-path]

set -e

DB_TYPE=$1
PROJECT=${2:-.}

if [ -z "$DB_TYPE" ]; then
    echo "Usage: $0 <db-type> [project-path]"
    echo ""
    echo "Database types:"
    echo "  mysql   - MySQL/MariaDB"
    echo "  redis   - Redis"
    echo "  mongo   - MongoDB"
    exit 1
fi

echo "Setting up $DB_TYPE database service"

case $DB_TYPE in
    mysql)
        cat > "$PROJECT/service/dbd.lua" << 'EOF'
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
        charset = conf.charset or "utf8mb4",
        max_packet_size = conf.max_packet_size or 1024 * 1024
    })

    if not db then
        return false
    end

    skynet.error("MySQL connected:", db.database)
    return true
end

function CMD.query(sql)
    if not db then
        return nil, "Not connected"
    end
    return db:query(sql)
end

function CMD.execute(stmt, ...)
    if not db then
        return nil, "Not connected"
    end
    return db:execute(stmt, ...)
end

function CMD.prepare(sql)
    if not db then
        return nil, "Not connected"
    end
    return db:prepare(sql)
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
    skynet.error("Database service (MySQL) started")
end)
EOF

        # Create MySQL config
        cat > "$PROJECT/config.mysql" << EOF
-- MySQL Configuration
mysql_config = {
    host = "127.0.0.1",
    port = 3306,
    database = "mygame",
    user = "root",
    password = "",
    charset = "utf8mb4",
    max_packet_size = 1024 * 1024
}
EOF
        ;;

    redis)
        cat > "$PROJECT/service/dbd.lua" << 'EOF'
local skynet = require "skynet"
local redis = require "skynet.db.redis"

local db
local CMD = {}

function CMD.connect(conf)
    db = redis.connect({
        host = conf.host or "127.0.0.1",
        port = conf.port or 6379,
        db = conf.db or 0,
        auth = conf.auth
    })

    if not db then
        return false
    end

    skynet.error("Redis connected")
    return true
end

function CMD.get(key)
    if not db then
        return nil, "Not connected"
    end
    return db:get(key)
end

function CMD.set(key, value)
    if not db then
        return false, "Not connected"
    end
    return db:set(key, value)
end

function CMD.del(key)
    if not db then
        return false, "Not connected"
    end
    return db:del(key)
end

function CMD.expire(key, seconds)
    if not db then
        return false, "Not connected"
    end
    return db:expire(key, seconds)
end

function CMD.hget(key, field)
    if not db then
        return nil, "Not connected"
    end
    return db:hget(key, field)
end

function CMD.hset(key, field, value)
    if not db then
        return false, "Not connected"
    end
    return db:hset(key, field, value)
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
    skynet.error("Database service (Redis) started")
end)
EOF

        # Create Redis config
        cat > "$PROJECT/config.redis" << EOF
-- Redis Configuration
redis_config = {
    host = "127.0.0.1",
    port = 6379,
    db = 0,
    auth = nil  -- Set password if needed
}
EOF
        ;;

    mongo)
        cat > "$PROJECT/service/dbd.lua" << 'EOF'
local skynet = require "skynet"
local mongo = require "skynet.db.mongo"

local db
local CMD = {}

function CMD.connect(conf)
    db = mongo.connect({
        host = conf.host or "127.0.0.1",
        port = conf.port or 27017,
        username = conf.username,
        password = conf.password,
        authdb = conf.authdb or "admin"
    })

    if not db then
        return false
    end

    skynet.error("MongoDB connected")
    return true
end

function CMD.get_db(dbname)
    if not db then
        return nil, "Not connected"
    end
    return db:getDB(dbname)
end

function CMD.get_collection(dbname, collname)
    if not db then
        return nil, "Not connected"
    end
    local database = db:getDB(dbname)
    return database:getCollection(collname)
end

function CMD.insert(dbname, collname, doc)
    if not db then
        return false, "Not connected"
    end
    local coll = db:getCollection(dbname, collname)
    return coll:insert(doc)
end

function CMD.find(dbname, collname, query, selector)
    if not db then
        return nil, "Not connected"
    end
    local coll = db:getCollection(dbname, collname)
    return coll:findOne(query, selector)
end

function CMD.update(dbname, collname, query, update, upsert, multi)
    if not db then
        return false, "Not connected"
    end
    local coll = db:getCollection(dbname, collname)
    return coll:update(query, update, upsert, multi)
end

function CMD.delete(dbname, collname, query)
    if not db then
        return false, "Not connected"
    end
    local coll = db:getCollection(dbname, collname)
    return coll:delete(query)
end

function CMD.close()
    if db then
        db:disconnect()
        db = nil
    end
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("Database service (MongoDB) started")
end)
EOF

        # Create MongoDB config
        cat > "$PROJECT/config.mongo" << EOF
-- MongoDB Configuration
mongo_config = {
    host = "127.0.0.1",
    port = 27017,
    username = nil,
    password = nil,
    authdb = "admin"
}
EOF
        ;;

    *)
        echo "Error: Unknown database type: $DB_TYPE"
        echo "Supported types: mysql, redis, mongo"
        exit 1
        ;;
esac

echo "Database service created: $PROJECT/service/dbd.lua"
echo "Configuration file: $PROJECT/config.$DB_TYPE"
echo ""
echo "Next steps:"
echo "  1. Edit config.$DB_TYPE with your database credentials"
echo "  2. In main.lua, load the database service:"
echo "     skynet.uniqueservice(\"dbd\")"
echo "  3. Connect to database:"
echo "     skynet.call(\"dbd\", \"lua\", \"connect\", mysql_config)"
echo "  4. Use database:"
echo "     skynet.call(\"dbd\", \"lua\", \"query\", \"SELECT * FROM users\")"
