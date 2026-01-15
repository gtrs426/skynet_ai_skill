# Skynet Debugging Guide

This guide covers debugging techniques and tools for Skynet game servers.

## Table of Contents

1. [Debug Console](#debug-console)
2. [Logging](#logging)
3. [Service Inspection](#service-inspection)
4. [Message Tracing](#message-tracing)
5. [Memory Profiling](#memory-profiling)
6. [Performance Monitoring](#performance-monitoring)
7. [Common Issues](#common-issues)

## Debug Console

Skynet provides a built-in debug console for inspecting and controlling services.

### Starting the Debug Console

```lua
-- In main.lua
skynet.newservice("debug_console", 8000)
```

### Connecting

```bash
telnet localhost 8000
```

### Console Commands

#### List Services

```
list
```

Shows all running services with their handles.

#### Call Service Command

```
call <address> <command> [args...]
```

Example:
```
call :01000001 ping
call :01000002 get_user_data 1000
```

#### Kill Service

```
kill <address>
```

Example:
```
kill :01000002
```

**Warning:** This immediately terminates the service.

#### Service Statistics

```
stat
```

Shows statistics for all services:
- Message count
- Message bytes
- CPU time

#### Memory Usage

```
mem <address>
```

Shows memory usage for a specific service.

```
mem
```

Shows memory usage for all services.

#### Force Garbage Collection

```
gc
```

Forces garbage collection in all Lua services.

#### Service Information

```
info <address>
```

Shows detailed information about a service.

#### Inject Code

```
inject <address> <filename>
```

Loads and executes a Lua file in the service context.

### Example Debug Session

```bash
$ telnet localhost 8000
> list
:01000001      0       0       watchdog
:01000002      0       0       agent
:01000003      0       0       gate

> call :01000001 ping
pong

> mem :01000002
Memory: 45.2 KB

> stat
:01000001  1234  567890
:01000002  5678  1234567

> kill :01000002
Killed
```

## Logging

### Using skynet.error()

```lua
skynet.error("Error message")
skynet.error("User logged in:", uid)
skynet.error(string.format("Health: %d/%d", hp, max_hp))
```

### Log Levels

Skynet doesn't have log levels, but you can prefix messages:

```lua
skynet.error("[ERROR] Failed to connect to database")
skynet.error("[WARN] High latency detected")
skynet.error("[INFO] User logged in")
skynet.error("[DEBUG] Processing request")
```

### Log to File

Configure in config file:

```lua
logger = nil  -- Use default logger
logpath = "."  -- Log directory
```

Logs are written to files with timestamps.

### Per-Service Logging

```lua
-- Enable logging for a specific service
skynet.call(".launcher", "lua", "LOGLAUNCH", "snlua", "myservice")
```

### Structured Logging

```lua
local function log_event(event, data)
    skynet.error(string.format("[%s] %s", event,
        require "serpent".block(data)))
end

log_event("user_login", {
    uid = uid,
    ip = ip,
    timestamp = os.time()
})
```

## Service Inspection

### Check Service Status

```lua
local list = skynet.call(".launcher", "lua", "LIST")
for addr, name in pairs(list) do
    print(addr, name)
end
```

### Query Service by Name

```lua
local addr = skynet.queryservice("database")
if addr then
    print("Database service at:", addr)
end
```

### Service Info

```lua
local info = skynet.call(".launcher", "lua", "INFO", addr)
print(info)
```

## Message Tracing

### Enable Message Tracing

```lua
-- In service
skynet.trace(true)
```

### Trace Specific Protocol

```lua
skynet.traceproto("lua", true)
```

### Trace in Debug Console

```
trace <address> <protocol> on
trace :01000001 lua on
```

Turn off:
```
trace <address> <protocol> off
```

### Trace All Messages

```lua
-- In service
skynet.register_protocol {
    name = "debug",
    id = skynet.PTYPE_TRACE,
    dispatch = function(source, session, type, ...)
        skynet.error("Message from:", source, "type:", type)
    end
}
```

### Message Logging

```lua
-- Wrap skynet.call to log messages
local old_call = skynet.call
function skynet.call(addr, typename, ...)
    skynet.error("Calling:", addr, typename, ...)
    local result = {old_call(addr, typename, ...)}
    skynet.error("Response:", unpack(result))
    return unpack(result)
end
```

## Memory Profiling

### Check Memory Usage

```lua
-- In debug console
mem

-- Or programmatically
local mem = collectgarbage("count")
skynet.error("Memory:", mem, "KB")
```

### Force Garbage Collection

```lua
collectgarbage("collect")
```

### Memory Leak Detection

```lua
-- Track service count
local service_count = 0

function CMD.create_agent()
    local agent = skynet.newservice("agent")
    service_count = service_count + 1
    skynet.error("Active agents:", service_count)
    return agent
end

function CMD.destroy_agent(agent)
    skynet.kill(agent)
    service_count = service_count - 1
    skynet.error("Active agents:", service_count)
end
```

### Memory Profiling Table

```lua
local function count_table(t)
    local n = 0
    for k, v in pairs(t) do
        n = n + 1
    end
    return n
end

skynet.error("Players:", count_table(players))
skynet.error("Rooms:", count_table(rooms))
```

## Performance Monitoring

### Enable Statistics

```lua
skynet.stat(true)  -- Enable CPU statistics
```

### Check Statistics

```lua
-- In debug console
stat

-- Output: address message_count bytes cpu_time
```

### Profile Specific Operation

```lua
local start = skynet.now()
-- ... operation ...
local elapsed = skynet.now() - start
skynet.error("Operation took:", elapsed, "cs")
```

### Response Time Tracking

```lua
function CMD.slow_operation()
    local start = skynet.now()

    -- Do work
    local result = do_work()

    local elapsed = skynet.now() - start
    skynet.error("slow_operation took:", elapsed, "cs")

    return result
end
```

### Monitor Service Queue Depth

```lua
-- Check if service is overloaded
local qdepth = skynet.mqlen()  -- Requires C API
if qdepth > 1000 then
    skynet.error("WARNING: Queue depth:", qdepth)
end
```

## Common Issues

### Service Not Responding

**Symptoms:** `skynet.call()` hangs forever

**Causes:**
1. Service forgot to call `skynet.ret()`
2. Service is blocked in infinite loop
3. Service crashed

**Debug:**
```lua
-- Check if service exists
local addr = skynet.queryservice("myservice")
if not addr then
    skynet.error("Service not found!")
end

-- Use debug console
telnet localhost 8000
> list
> stat <address>
```

**Fix:**
```lua
-- Always call skynet.ret()
skynet.dispatch("lua", function(session, source, cmd, ...)
    local f = assert(CMD[cmd])
    skynet.ret(skynet.pack(f(...)))  -- Don't forget!
end)
```

### Deadlock

**Symptoms:** Multiple services waiting for each other

**Example:**
```lua
-- Service A
skynet.call(service_b, "lua", "func")

-- Service B
skynet.call(service_a, "lua", "func")
```

**Fix:**
- Use `skynet.send()` for one-way messages
- Use timeouts
- Redesign to avoid circular dependencies

### Memory Leak

**Symptoms:** Memory usage grows over time

**Debug:**
```lua
-- Monitor memory
skynet.fork(function()
    while true do
        local mem = collectgarbage("count")
        skynet.error("Memory:", mem, "KB")
        skynet.sleep(1000)  -- Check every 10 seconds
    end
end)
```

**Common causes:**
- Not closing database connections
- Accumulating data in tables
- Not cleaning up after players leave

### High CPU Usage

**Symptoms:** Server slow, high CPU

**Debug:**
```bash
# In debug console
> stat

# Look for high message_count or cpu_time
```

**Fix:**
- Reduce polling frequency
- Use `skynet.sleep()` instead of busy loops
- Optimize hot paths

### Connection Issues

**Symptoms:** Clients can't connect

**Debug:**
```bash
# Check if gate is running
> list
# Look for gate service

# Check watchdog
> call <watchdog_addr> start
```

**Fix:**
```lua
-- Ensure gate is started
local gate = skynet.newservice("gate")
skynet.call(watchdog, "lua", "start", {
    port = 8888,
    maxclient = 1000
})
```

### Protocol Errors

**Symptoms:** Client messages not handled

**Debug:**
```lua
-- Log all incoming messages
skynet.register_protocol {
    name = "client",
    id = skynet.PTYPE_CLIENT,
    unpack = function(msg, sz)
        skynet.error("Received:", msg, sz)
        return proto:decode(msg, sz)
    end,
    dispatch = function(...)
        skynet.error("Dispatching...")
        -- ...
    end
}
```

## Advanced Debugging

### Remote Debugging

```lua
-- Enable remote debug
skynet.require "skynet.remotedebug"

skynet.start(function()
    skynet.remotedebug.start()
end)
```

### Code Injection

```lua
-- Inject code into running service
-- In debug console:
inject :01000001 /path/to/script.lua
```

### Service Hooks

```lua
-- Wrap service calls
local old_newservice = skynet.newservice
function skynet.newservice(name, ...)
    skynet.error("Creating service:", name)
    return old_newservice(name, ...)
end
```

### Debug Messages

```lua
-- Enable debug messages for specific service
skynet.call(".launcher", "lua", "DEBUG", addr)
```

## Production Debugging

### Log Aggregation

```lua
-- Send logs to central service
local old_error = skynet.error
function skynet.error(...)
    local msg = table.concat({...}, " ")
    skynet.send("log_service", "lua", "log", msg)
    old_error(...)
end
```

### Metrics Collection

```lua
-- Collect metrics
local metrics = {
    requests = 0,
    errors = 0,
    latency = 0
}

function CMD.handle_request()
    local start = skynet.now()
    metrics.requests = metrics.requests + 1

    local ok, err = pcall(function()
        -- Handle request
    end)

    if not ok then
        metrics.errors = metrics.errors + 1
    end

    metrics.latency = metrics.latency + (skynet.now() - start)
end
```

### Alerting

```lua
-- Alert on errors
skynet.fork(function()
    while true do
        if metrics.errors > 100 then
            skynet.error("ALERT: High error rate:", metrics.errors)
            -- Send alert
        end
        skynet.sleep(1000)  -- Check every 10 seconds
    end
end)
```

## Tips

1. **Start debug console early** in main.lua
2. **Use descriptive service names** for easier debugging
3. **Log important events** (login, logout, errors)
4. **Monitor memory and CPU** regularly
5. **Test with debug console** before deployment
6. **Enable statistics** in development
7. **Profile before optimizing** - measure first
8. **Use timeouts** for external calls
9. **Clean up resources** (connections, data)
10. **Document common issues** for your team
