# Protocol Handling Examples

Examples showing how to use sproto for client-server protocol handling in Skynet.

## Sproto Overview

**Sproto** is Skynet's protocol encoding/decoding library:
- Binary format for efficient network transmission
- Type-safe with schema validation
- Automatic code generation for C/Lua clients
- Support for request/response and push messages

## Files

Reference files from Skynet:
- [`../../examples/proto.lua`](../../examples/proto.lua) - Protocol definitions
- [`../../examples/agent.lua`](../../examples/agent.lua) - Protocol handler in agent
- [`../../service/protoloader.lua`](../../service/protoloader.lua) - Protocol loader

## Protocol Definition

### Basic Structure

```lua
local sprotoparser = require "sprotoparser"

-- Client to Server messages
local c2s = sprotoparser.parse [[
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

    move 2 {
        request {
            x 0 : integer
            y 1 : integer
        }
    }
]]

-- Server to Client messages
local s2c = sprotoparser.parse [[
    .package {
        type 0 : integer
        session 1 : integer
    }

    heartbeat 1 {}

    player_enter 2 {
        uid 0 : integer
        name 1 : string
        x 2 : integer
        y 3 : integer
    }

    kick 3 {
        reason 0 : string
    }
]]
```

### Message Types

**Request/Response** (C2S):
```lua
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
```

**One-way Request** (C2S):
```lua
move 2 {
    request {
        x 0 : integer
        y 1 : integer
    }
}
```

**Push Message** (S2C):
```lua
player_enter 2 {
    uid 0 : integer
    name 1 : string
    x 2 : integer
    y 3 : integer
}
```

## Protocol Loader

Create a service to load and register protocols:

```lua
-- service/protoloader.lua
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local c2s = require "proto.c2s"
local s2c = require "proto.s2c"

skynet.start(function()
    -- Index 1: C2S protocol
    sprotoloader.save(1, c2s)

    -- Index 2: S2C protocol
    sprotoloader.save(2, s2c)

    skynet.register "protoloader"
end)
```

## Using Protocols in Agent

```lua
-- service/agent.lua
local skynet = require "skynet"
local sprotoloader = require "sprotoloader"

local CMD = {}
local REQUEST = {}

-- Handle login request
function REQUEST:login(args)
    skynet.error("Login:", args.username, args.password)

    -- Verify credentials
    if args.username == "test" and args.password == "123456" then
        return { ok = true, token = "abc123" }
    else
        return { ok = false }
    end
end

-- Handle move request
function REQUEST:move(args)
    skynet.error("Move to:", args.x, args.y)
    -- Process movement
    -- No response needed
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)

    -- Load protocols
    local host = sprotoloader.load(1)
    local sender = sprotoloader.load(2)

    -- Register client protocol handler
    skynet.register_protocol {
        name = "client",
        id = skynet.PTYPE_CLIENT,
        unpack = function(msg, sz)
            return host:decode(msg, sz)
        end,
        dispatch = function(fd, msg, sz)
            local type, name, args, response = host:dispatch(msg, sz)

            if type == "REQUEST" then
                -- Handle request from client
                local f = assert(REQUEST[name])
                local r = f(args)

                if response then
                    -- Send response back
                    return response(r)
                end
            elseif type == "RESPONSE" then
                -- Handle response from client (rare)
                skynet.error("Response from client:", name)
            end
        end
    }
end)
```

## Sending Messages to Client

```lua
-- Push message to client (no response expected)
local sender = sprotoloader.load(2)

-- Encode push message
local msg = sender:encode("player_enter", {
    uid = 1000,
    name = "Player1",
    x = 100,
    y = 200
})

-- Send to client via gate
skynet.call(gate, "lua", "write", client_fd, msg)
```

## Type System

### Basic Types

```
boolean  - true/false
integer  - Signed integer
string   - String
```

### Advanced Types

```
type_name user {
    uid 0 : integer
    name 1 : string
}

login 1 {
    request {
        user 0 : user(user)  -- Nested type
    }
}
```

### Arrays

```
items 1 {
    request {
        item_ids 0 : *integer  -- Array of integers
    }
}
```

## Running the Example

```bash
cd /root/skynet

# Start server with protocol handling
./skynet examples/config

# Test with client
./3rd/lua/lua examples/client.lua
```

## Best Practices

1. **Separate C2S and S2C** - Keep client-to-server and server-to-client messages separate
2. **Use request/response for RPC** - When client expects a response
3. **Use one-way for notifications** - When no response needed
4. **Version your protocols** - Add version field for compatibility
5. **Keep messages small** - Sproto works best with smaller messages
6. **Validate input** - Always validate client input
7. **Handle unknown messages** - Return error for invalid requests

## Common Patterns

### Request with Response

Client sends request → Server processes → Server responds

```lua
-- C2S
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

-- Server handler
function REQUEST:login(args)
    return { ok = true, token = "xxx" }  -- Auto-sent as response
end
```

### One-way Notification

Client sends message → Server processes → No response

```lua
-- C2S
heartbeat 1 {
    request {
        timestamp 0 : integer
    }
}

-- Server handler
function REQUEST:heartbeat(args)
    -- Process heartbeat, no response
end
```

### Server Push

Server sends message → Client receives

```lua
-- S2C
broadcast 1 {
    message 0 : string
}

-- Server sends
local msg = sender:encode("broadcast", { message = "Hello" })
skynet.call(gate, "lua", "write", client_fd, msg)
```

## Protocol Versioning

Add version field for backward compatibility:

```lua
.login 1 {
    request {
        version 0 : string  -- "1.0"
        username 1 : string
        password 2 : string
    }
    response {
        ok 0 : boolean
        token 1 : string
    }
}
```

Handle old versions:

```lua
function REQUEST:login(args)
    local version = args.version or "1.0"

    if version == "1.0" then
        -- Old version handling
    elseif version == "2.0" then
        -- New version handling
    end
end
```
