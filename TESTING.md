# Skynet Skill Testing Guide

## Quick Verification

Test the Skynet skill by creating a sample game project.

### Test 1: Project Scaffolding

```bash
cd /root/skynet/.claude/skills/skynet/scripts
./scaffold-project.sh samplegame
```

**Expected output:**
- Directory structure created
- Config files generated
- Service templates created
- Start script created

**Verify:**
```bash
ls -la samplegame/
ls -la samplegame/service/
ls -la samplegame/proto/
```

### Test 2: Service Generation

```bash
./generate-service.sh player agent samplegame
./generate-service.sh battle basic samplegame
```

**Expected output:**
- `samplegame/service/player.lua` created with agent pattern
- `samplegame/service/battle.lua` created with basic pattern

**Verify:**
```bash
cat samplegame/service/player.lua
cat samplegame/service/battle.lua
```

### Test 3: Database Integration

```bash
./setup-database.sh redis samplegame
```

**Expected output:**
- `samplegame/service/dbd.lua` created with Redis wrapper
- `samplegame/config.redis` created with Redis configuration

**Verify:**
```bash
cat samplegame/service/dbd.lua | head -20
cat samplegame/config.redis
```

### Test 4: Protocol Management

```bash
./add-protocol.sh login samplegame
```

**Expected output:**
- `samplegame/proto/login.lua` created with protocol template
- `samplegame/service/protoloader.lua` updated to include login protocol

**Verify:**
```bash
cat samplegame/proto/login.lua
grep "login" samplegame/service/protoloader.lua
```

### Test 5: Documentation Access

```bash
# Check SKILL.md
cat /root/skynet/.claude/skills/skynet/SKILL.md | head -50

# Check README
cat /root/skynet/.claude/skills/skynet/README.md | head -50

# Check examples
ls -la /root/skynet/.claude/skills/skynet/examples/

# Check references
ls -la /root/skynet/.claude/skills/skynet/references/
```

## Integration Test

Create a complete working game project:

```bash
# 1. Create project
./scaffold-project.sh testgame

# 2. Add game services
./generate-service.sh room agent testgame
./generate-service.sh chat basic testgame

# 3. Add database
./setup-database.sh mysql testgame

# 4. Add protocols
./add-protocol.sh game testgame

# 5. Verify structure
find testgame -type f -name "*.lua" | sort
```

Expected files:
```
testgame/
├── config
├── config.path
├── main.lua
├── service/
│   ├── watchdog.lua
│   ├── agent.lua
│   ├── protoloader.lua
│   ├── room.lua
│   ├── chat.lua
│   └── dbd.lua
├── proto/
│   └── game.lua
└── scripts/
    └── start.sh
```

## Cleanup

Remove test projects:
```bash
rm -rf samplegame testgame
```

## Success Criteria

✅ All scripts run without errors
✅ Generated files are valid Lua
✅ Project structure matches expected layout
✅ Services follow Skynet patterns
✅ Documentation is accessible and clear
✅ Examples reference correct files

## Known Issues

- None currently

## Reporting Issues

If you encounter any issues:
1. Check the script output for error messages
2. Verify file permissions (scripts should be executable)
3. Ensure you're in the correct directory
4. Check that Skynet is properly installed
