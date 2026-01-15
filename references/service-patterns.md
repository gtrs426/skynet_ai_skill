# Skynet Service Patterns

This document covers common service patterns used in Skynet game server development.

## Table of Contents

1. [Basic Service Pattern](#basic-service-pattern)
2. [Watchdog-Agent-Gate Pattern](#watchdog-agent-gate-pattern)
3. [Singleton Service Pattern](#singleton-service-pattern)
4. [Service Per Player Pattern](#service-per-player-pattern)
5. [Database Service Pattern](#database-service-pattern)
6. [Protocol Handler Pattern](#protocol-handler-pattern)
7. [Message Handler Pattern](#message-handler-pattern)
8. [Best Practices](#best-practices)

## Basic Service Pattern

The simplest service pattern for handling RPC calls.

```lua
local skynet = require "skynet"

local CMD = {}

function CMD.foo(args)
    -- Process command
    return result
end

function CMD.bar(x, y)
    return x + y
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("Service started")
end)
```

**Key Points:**
- `CMD` table holds all command handlers
- `skynet.dispatch()` registers the message handler
- `skynet.ret()` sends response back
- `skynet.pack()` packages return values

## Watchdog-Agent-Gate Pattern

Standard pattern for handling client connections.

### Watchdog Service

Manages client connections and spawns agents.

```lua
local skynet = require "skynet"

local CMD = {}
local SOCKET = {}
local gate
local agent = {}

function SOCKET.open(fd, addr)
    skynet.error("New client:", addr)
    -- Spawn one agent per client
    agent[fd] = skynet.newservice("agent")
    skynet.call(agent[fd], "lua", "start", {
        gate = gate,
        client = fd,
        watchdog = skynet.self()
    })
end

function SOCKET.close(fd)
    close_agent(fd)
end

function SOCKET.error(fd, msg)
    close_agent(fd)
end

local function close_agent(fd)
    local a = agent[fd]
    agent[fd] = nil
    if a then
        skynet.call(gate, "lua", "kick", fd)
        skynet.send(a, "lua", "disconnect")
    end
end

function CMD.start(conf)
    gate = skynet.newservice("gate")
    return skynet.call(gate, "lua", "open", conf)
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, subcmd, ...)
        if cmd == "socket" then
            SOCKET[subcmd](...)
        else
            local f = assert(CMD[cmd])
            skynet.ret(skynet.pack(f(...)))
        end
    end)
end)
```

### Agent Service

Represents a single client session.

```lua
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local CMD = {}
local REQUEST = {}
local client_fd
local gate

-- Request handlers from client
function REQUEST:login(args)
    -- Validate login
    return { ok = true, token = "xxx" }
end

function REQUEST:move(args)
    -- Process movement
end

-- Command handlers from other services
function CMD.start(conf)
    client_fd = conf.client
    gate = conf.gate
    skynet.call(gate, "lua", "forward", client_fd)
end

function CMD.disconnect()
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
            return proto:decode(msg, sz)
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
```

## Singleton Service Pattern

For services that should have only one instance.

```lua
-- In main.lua or initialization
local db = skynet.uniqueservice("database")
skynet.name("database", db)

-- Use from anywhere
local result = skynet.call("database", "lua", "query", sql)
```

**Use cases:**
- Database connection pool
- Global configuration service
- Shared data service
- Service manager

## Service Per Player Pattern

Create one dedicated service per player.

```lua
-- player_mgr.lua
local players = {}

function CMD.login(uid, agent)
    players[uid] = agent
    skynet.call(agent, "lua", "load_data", uid)
end

function CMD.logout(uid)
    players[uid] = nil
end

-- player.lua (one instance per player)
local uid
local data = {}

function CMD.load_data(player_uid)
    uid = player_uid
    -- Load from database
    data = skynet.call("database", "lua", "get_player", uid)
end

function CMD.save()
    -- Save to database
    skynet.call("database", "lua", "save_player", uid, data)
end
```

**Benefits:**
- Isolated player state
- Easy to reason about
- Simple debugging
- Can be hot-reloaded per player

## Database Service Pattern

Wrapper service for database operations.

```lua
local skynet = require "skynet"
local mysql = require "skynet.db.mysql"

local db
local CMD = {}

function CMD.connect(conf)
    db = mysql.connect(conf)
    return true
end

function CMD.query(sql)
    return db:query(sql)
end

function CMD.execute(stmt, ...)
    return db:execute(stmt, ...)
end

function CMD.get_player(uid)
    local stmt = db:prepare("SELECT * FROM players WHERE uid=?")
    local result = db:execute(stmt, uid)
    db:stmt_close(stmt)
    return result[1]
end

function CMD.save_player(uid, data)
    local stmt = db:prepare("UPDATE players SET level=?, exp=? WHERE uid=?")
    db:execute(stmt, data.level, data.exp, uid)
    db:stmt_close(stmt)
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
end)
```

**Use as singleton:**
```lua
local db = skynet.uniqueservice("dbd")
skynet.call(db, "lua", "connect", db_config)
```

## Protocol Handler Pattern

Service that handles client-server protocols.

```lua
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local REQUEST = {}

function REQUEST:get_user_data(args)
    local uid = args.uid
    -- Fetch user data
    return { uid = uid, name = "Player", level = 10 }
end

function REQUEST:update_profile(args)
    -- Update profile
    return { ok = true }
end

skynet.start(function()
    local host = sprotoloader.load(1)

    skynet.register_protocol {
        name = "client",
        id = skynet.PTYPE_CLIENT,
        unpack = function(msg, sz)
            return host:decode(msg, sz)
        end,
        dispatch = function(fd, msg, sz)
            local type, name, args, response = host:dispatch(msg, sz)

            if type == "REQUEST" then
                local f = assert(REQUEST[name], name)
                local r = f(args)
                if response then
                    response(r)
                end
            end
        end
    }
end)
```

## Message Handler Pattern

Handle different message types beyond "lua".

```lua
-- Custom protocol
skynet.register_protocol {
    name = "custom",
    id = 100,  -- Custom message type
    pack = function(...)
        return string.format("%s", table.concat({...}, ","))
    end,
    unpack = function(msg)
        return string.split(msg, ",")
    end,
    dispatch = function(session, source, ...)
        -- Handle custom message
        skynet.ret(skynet.pack(...))
    end
}

-- Send custom message
skynet.call(addr, "custom", arg1, arg2)
```

## Best Practices

### 1. Use CMD Table Pattern

Always use CMD table for organization:

```lua
local CMD = {}

function CMD.command1()
end

function CMD.command2()
end
```

### 2. Handle Errors Properly

```lua
function CMD.dangerous_command()
    local ok, err = pcall(function()
        -- Dangerous operation
    end)

    if not ok then
        skynet.error("Error:", err)
        return { error = err }
    end
end
```

### 3. Avoid Circular Dependencies

```lua
-- Bad: Service A calls Service B, Service B calls Service A
-- Good: Use callback pattern or event system

-- Service A
skynet.call(service_b, "lua", "process", data, function(result)
    -- Handle result
end)

-- Service B
function CMD.process(data, callback)
    local result = process_data(data)
    skynet.call(source, "lua", "callback", callback, result)
end
```

### 4. Use Unique Services for Singletons

```lua
-- Create
local db = skynet.uniqueservice("database")

-- Access from anywhere
skynet.call("database", "lua", "query", sql)
```

### 5. Name Services for Easy Access

```lua
-- Register name
skynet.name(".myservice", service_handle)

-- Access by name
skynet.call(".myservice", "lua", "command")
```

### 6. Log Important Events

```lua
skynet.error("User logged in:", uid)
skynet.error("Battle started:", room_id)
skynet.error("Error:", err)
```

### 7. Use Timeouts for External Calls

```lua
local timeout = skynet.starttime() + 500  -- 5 seconds
skynet.call(service, "lua", "slow_operation")

-- Or use response object with timeout
local response = skynet.response()
skynet.call(service, "lua", "operation")
```

### 8. Profile Performance

```lua
skynet.stat(true)  -- Enable statistics
-- Check statistics via debug console
```

### 9. Clean Up on Exit

```lua
function CMD.cleanup()
    -- Save data
    -- Close connections
    -- Notify other services
end

skynet.register_protocol {
    name = "system",
    id = skynet.PTYPE_SYSTEM,
    dispatch = function()
        CMD.cleanup()
    end
}
```

### 10. Test Services Individually

```lua
-- test/testmyservice.lua
local skynet = require "skynet"

skynet.start(function()
    local service = skynet.newservice("myservice")

    -- Test commands
    local result = skynet.call(service, "lua", "command", args)
    assert(result == expected)

    skynet.error("All tests passed")
    skynet.exit()
end)
```

## Anti-Patterns to Avoid

### 1. Don't Use Global Variables for State

```lua
-- Bad
global_state = {}

-- Good: Use service-local state
local state = {}
```

### 2. Don't Block in Commands

```lua
-- Bad: Long-running operation blocks service
function CMD.process()
    while true do
        -- Something that takes forever
    end
end

-- Good: Use coroutines
function CMD.process()
    skynet.fork(function()
        while true do
            -- Process
            skynet.sleep(100)
        end
    end)
end
```

### 3. Don't Create Too Many Services

One agent per player is fine, but don't create services for everything.

### 4. Don't Forget skynet.ret()

Always call `skynet.ret()` in dispatch handlers when response is expected.

```lua
skynet.dispatch("lua", function(session, source, cmd, ...)
    local f = assert(CMD[cmd])
    skynet.ret(skynet.pack(f(...)))  -- Don't forget this!
end)
```

## Common Mistakes

1. **Not handling errors** - Always use `pcall()` for risky operations
2. **Circular calls** - Avoid service A calling B which calls A
3. **Forgetting skynet.ret()** - Caller will hang forever
4. **Blocking operations** - Use coroutines for async operations
5. **Not cleaning up** - Close connections and free resources
6. **Too many services** - Balance granularity and complexity
7. **Not logging** - Log important events for debugging
8. **Not testing** - Test services individually before integration
