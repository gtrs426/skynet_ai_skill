# Skynet Skill for Claude Code

A comprehensive Claude Code skill for developing game servers with the Skynet framework.

## About

This skill helps you create and manage Skynet game server projects with automated scaffolding, service generation, protocol management, and database integration.

## Features

- **Project Scaffolding**: Generate complete Skynet game projects with standard structure
- **Service Generation**: Create services following Skynet patterns
- **Protocol Management**: Add and manage sproto protocols
- **Database Integration**: Configure MySQL, Redis, MongoDB
- **Service Debugging**: Debug and monitor Skynet services

## Quick Start

### Create a New Game Project

```bash
cd /root/skynet
./.claude/skills/skynet/scripts/scaffold-project.sh mygame
```

This creates a complete project structure:
```
mygame/
├── config                 # Skynet configuration
├── config.path            # Path configuration
├── main.lua              # Entry point
├── service/              # Game services
│   ├── watchdog.lua     # Connection manager
│   ├── agent.lua        # Player agent
│   └── protoloader.lua  # Protocol loader
├── proto/               # Protocol definitions
└── scripts/             # Utility scripts
```

### Run the Game Server

```bash
cd mygame
./scripts/start.sh
```

### Connect to Debug Console

```bash
telnet localhost 8000
```

## Scripts

### scaffold-project.sh

Create a new Skynet game project.

```bash
./scaffold-project.sh <project-name>
```

Example:
```bash
./scaffold-project.sh mygame
```

### generate-service.sh

Generate a new service file.

```bash
./generate-service.sh <service-name> [pattern] [project-path]
```

Patterns:
- `basic` - Basic service with CMD table (default)
- `agent` - Agent service for client connections
- `database` - Database service wrapper
- `protocol` - Protocol handler service

Examples:
```bash
# Basic service
./generate-service.sh game

# Agent service
./generate-service.sh player agent

# Database service
./generate-service.sh dbd database mygame
```

### add-protocol.sh

Add a new sproto protocol definition.

```bash
./add-protocol.sh <protocol-name> [project-path]
```

Example:
```bash
./add-protocol.sh login mygame
```

### setup-database.sh

Configure database integration.

```bash
./setup-database.sh <db-type> [project-path]
```

Database types:
- `mysql` - MySQL/MariaDB
- `redis` - Redis
- `mongo` - MongoDB

Examples:
```bash
# MySQL
./setup-database.sh mysql mygame

# Redis
./setup-database.sh redis mygame

# MongoDB
./setup-database.sh mongo mygame
```

## Examples

The skill includes complete working examples:

- **basic-service** - Minimal service template
- **watchdog-agent-gate** - Client connection pattern
- **database-integration** - MySQL/Redis/MongoDB examples
- **protocol-handling** - Sproto protocol examples

See the [examples/](examples/) directory for details.

## References

Detailed documentation on specific topics:

- **service-patterns.md** - Common service patterns
- **database-integration.md** - Database usage patterns
- **protocol-guide.md** - Sproto protocol guide
- **configuration.md** - Config file reference
- **debugging-guide.md** - Debug console and debugging
- **deployment.md** - Build and deployment

See the [references/](references/) directory for details.

## Common Workflows

### Starting a New Game

```bash
# 1. Create project
cd /root/skynet
./.claude/skills/skynet/scripts/scaffold-project.sh mygame

# 2. Add database support
./.claude/skills/skynet/scripts/setup-database.sh mysql mygame

# 3. Add game services
./.claude/skills/skynet/scripts/generate-service.sh player agent mygame
./.claude/skills/skynet/scripts/generate-service.sh battle basic mygame

# 4. Add protocols
./.claude/skills/skynet/scripts/add-protocol.sh login mygame

# 5. Run
cd mygame
./scripts/start.sh
```

### Adding Features to Existing Game

```bash
# Add new service
./.claude/skills/skynet/scripts/generate-service.sh guild agent mygame

# Add new protocol
./.claude/skills/skynet/scripts/add-protocol.sh guild mygame

# Add caching with Redis
./.claude/skills/skynet/scripts/setup-database.sh redis mygame
```

### Debugging

```bash
# 1. Start server
cd mygame
./scripts/start.sh

# 2. Connect debug console
telnet localhost 8000

# 3. List services
> list

# 4. Check status
> stat

# 5. Call service
> call :01000002 ping

# 6. Check memory
> mem
```

## Skynet Architecture

Skynet uses an **actor model** where each service is an isolated actor:

- Each service has its own Lua state and message queue
- Services communicate via message passing
- Worker threads process messages concurrently
- No shared global state between services

### Key Concepts

**Service:**
```
Each service = isolated actor with own Lua state
```

**Communication:**
```lua
-- Request/Response (RPC)
local result = skynet.call(addr, "lua", "command", args)

-- One-way message
skynet.send(addr, "lua", "event", data)
```

**Service Pattern:**
```lua
local CMD = {}

function CMD.command_name(args)
    return result
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
end)
```

## Documentation

- [SKILL.md](SKILL.md) - Main skill documentation
- [examples/](examples/) - Working examples
- [references/](references/) - Detailed guides
- [Skynet Wiki](https://github.com/cloudwu/skynet/wiki) - Official documentation

## Contributing

To improve this skill:

1. Update scripts in [scripts/](scripts/)
2. Add examples in [examples/](examples/)
3. Update documentation in [references/](references/)
4. Test with real game projects

## License

This skill follows the same license as the Skynet framework.

## Resources

- [Skynet GitHub](https://github.com/cloudwu/skynet)
- [Skynet Wiki](https://github.com/cloudwu/skynet/wiki)
- [Skynet Examples](../../examples/)
- [Skynet Test Cases](../../test/)
