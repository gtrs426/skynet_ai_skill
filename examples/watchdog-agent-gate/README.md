# Watchdog-Agent-Gate Pattern Example

This example demonstrates the standard Skynet pattern for handling client connections.

## Pattern Overview

The **Watchdog-Agent-Gate** pattern is the standard way to handle client connections in Skynet:

### Components

1. **Watchdog** - Connection manager
   - Listens for new client connections
   - Spawns one agent service per client
   - Handles socket events (open, close, error)
   - Manages client lifecycle

2. **Agent** - Player agent
   - Represents a single client session
   - Handles protocol messages (sproto)
   - Processes client requests
   - Maintains player state

3. **Gate** - Gateway service
   - Manages TCP connections
   - Forwards messages between watchdog and agents
   - Handles low-level socket operations

## Files

Reference files from Skynet:
- [`../../examples/watchdog.lua`](../../examples/watchdog.lua) - Watchdog implementation
- [`../../examples/agent.lua`](../../examples/agent.lua) - Agent implementation
- [`../../service/gate.lua`](../../service/gate.lua) - Gate service (built-in)
- [`../../examples/main.lua`](../../examples/main.lua) - Entry point

## Running

```bash
cd /root/skynet
./skynet examples/config
```

This starts:
- Watchdog on port 8888
- Debug console on port 8000
- Gate service for connection management

## Testing

Use the example client:
```bash
./3rd/lua/lua examples/client.lua
```

Or connect via telnet:
```bash
telnet localhost 8888
```

## Debug Console

```bash
telnet localhost 8000
```

Commands:
- `list` - List all services (watchdog, gate, agents)
- `call <addr> <cmd>` - Call service command
- `kill <addr>` - Kill agent service

## Flow

1. Client connects to port 8888
2. Gate accepts connection and notifies watchdog
3. Watchdog spawns new agent service for this client
4. Agent initializes and registers with gate
5. Gate forwards client messages to agent
6. Agent processes messages and sends responses
7. On disconnect, watchdog cleans up agent

## Customization

To use this pattern in your game:

1. Copy `examples/watchdog.lua` to your project
2. Copy `examples/agent.lua` to your project
3. Modify agent to handle your game protocols
4. Add game logic to agent commands
5. Update main.lua to start your watchdog

See the project scaffolding script for automated setup:
```bash
./.claude/skills/skynet/scripts/scaffold-project.sh mygame
```
