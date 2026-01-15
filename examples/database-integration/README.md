# Database Integration Examples

Examples showing how to integrate MySQL, Redis, and MongoDB with Skynet.

## Files

Reference files from Skynet:
- [`../../test/testmysql.lua`](../../test/testmysql.lua) - MySQL test and examples
- [`../../test/testredis.lua`](../../test/testredis.lua) - Redis test and examples
- [`../../test/testmongodb.lua`](../../test/testmongodb.lua) - MongoDB test and examples
- [`../../lualib/skynet/db/mysql.lua`](../../lualib/skynet/db/mysql.lua) - MySQL driver
- [`../../lualib/skynet/db/redis.lua`](../../lualib/skynet/db/redis.lua) - Redis driver
- [`../../lualib/skynet/db/mongo.lua`](../../lualib/skynet/db/mongo.lua) - MongoDB driver

## MySQL Integration

### Connection

```lua
local mysql = require "skynet.db.mysql"

local db = mysql.connect({
    host = "127.0.0.1",
    port = 3306,
    database = "mygame",
    user = "root",
    password = "password",
    charset = "utf8mb4",
    max_packet_size = 1024 * 1024
})
```

### Basic Query

```lua
-- Simple query
local result = db:query("SELECT * FROM users WHERE id=1")

-- Insert
local result = db:query("INSERT INTO users (name) VALUES ('player')")
print("Insert ID:", result.insert_id)
```

### Prepared Statements (Recommended)

```lua
-- Prepare statement
local stmt = db:prepare("SELECT * FROM users WHERE name=?")

-- Execute with parameters
local result = db:execute(stmt, 'playername')

-- Close statement when done
db:stmt_close(stmt)
```

### Multi-Result Sets

```lua
local result = db:query("SELECT * FROM cats; SELECT * FROM dogs")
-- result[1] = first result set
-- result[2] = second result set
```

## Redis Integration

### Connection

```lua
local redis = require "skynet.db.redis"

local db = redis.connect({
    host = "127.0.0.1",
    port = 6379,
    db = 0,
    auth = "password"  -- optional
})
```

### Basic Operations

```lua
-- String operations
db:set("key", "value")
local value = db:get("key")
db:del("key")

-- Hash operations
db:hset("user:1000", "name", "player")
local name = db:hget("user:1000", "name")
local all = db:hgetall("user:1000")

-- Expiration
db:expire("key", 3600)  -- 1 hour
```

### Pub/Sub

```lua
-- Subscribe
db:subscribe("channel", function(msg)
    print("Received:", msg)
end)

-- Publish
db:publish("channel", "message")
```

## MongoDB Integration

### Connection

```lua
local mongo = require "skynet.db.mongo"

local db = mongo.connect({
    host = "127.0.0.1",
    port = 27017,
    username = "user",
    password = "pass",
    authdb = "admin"
})
```

### Basic Operations

```lua
-- Get collection
local users = db:getCollection("mygame", "users")

-- Insert
users:insert({name = "player", level = 10})

-- Find one
local result = users:findOne({name = "player"})

-- Update
users:update(
    {name = "player"},
    {["$set"] = {level = 11}}
)

-- Delete
users:delete({name = "player"})
```

## Running Tests

```bash
cd /root/skynet

# MySQL test
./skynet test/testmysql.lua

# Redis test
./skynet test/testredis.lua

# MongoDB test
./skynet test/testmongodb.lua
```

**Note:** You need to have the database running and configured in the test files.

## Using in Your Game

To add database support to your game:

```bash
# Use the setup script
cd /root/skynet
./skynet/.claude/skills/skynet/scripts/setup-database.sh mysql mygame
```

This creates:
- `mygame/service/dbd.lua` - Database service
- `mygame/config.mysql` - Database configuration

Then in your `main.lua`:

```lua
-- Start database service
skynet.uniqueservice("dbd")

-- Connect
local mysql_config = require "config.mysql"
skynet.call("dbd", "lua", "connect", mysql_config)

-- Use database
local result = skynet.call("dbd", "lua", "query", "SELECT * FROM users")
```

## Best Practices

1. **Use a single database service** - Create one `dbd` service for the whole cluster
2. **Use prepared statements** - For MySQL, prepare and reuse statements
3. **Handle connection errors** - Always check return values
4. **Use connection pooling** - For high traffic, consider connection pools
5. **Cache in Redis** - Use Redis for hot data, MySQL for persistent storage
6. **MongoDB for flexible schemas** - Good for player data that changes often

## Data Model Recommendations

- **MySQL**: Player accounts, transactions, structured data
- **Redis**: Session data, caching, real-time leaderboards, pub/sub
- **MongoDB**: Player profiles, game state, flexible schemas
