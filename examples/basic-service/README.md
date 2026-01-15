# Basic Service Example

A minimal Skynet service demonstrating the basic pattern.

## Files

- `service.lua` - Basic service with CMD table

## Running

```bash
cd /root/skynet
./skynet .claude/skills/skynet/examples/basic-service/service.lua
```

## Testing

The service provides three commands:
- `add(n)` - Add n to counter (default: 1)
- `get()` - Get counter value
- `reset()` - Reset counter to 0

Test via debug console:
```bash
telnet localhost 8000
```

Then:
```
call <service_addr> add 5
call <service_addr> get
call <service_addr> reset
```
