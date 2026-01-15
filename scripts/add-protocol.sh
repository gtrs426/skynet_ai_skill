#!/bin/bash
# Skynet Protocol Generator
# Usage: ./add-protocol.sh <protocol-name> [project-path]

set -e

PROTO_NAME=$1
PROJECT=${2:-.}

if [ -z "$PROTO_NAME" ]; then
    echo "Usage: $0 <protocol-name> [project-path]"
    exit 1
fi

PROTO_FILE="$PROJECT/proto/$PROTO_NAME.lua"

if [ -f "$PROTO_FILE" ]; then
    echo "Error: Protocol file $PROTO_FILE already exists"
    exit 1
fi

echo "Generating protocol: $PROTO_NAME"

cat > "$PROTO_FILE" << EOF
local sprotoparser = require "sprotoparser"

local proto = {}

-- Client to Server messages
proto.c2s = sprotoparser.parse [[
    .package {
        type 0 : integer
        session 1 : integer
    }

    -- Add your C2S messages here
    -- Example:
    -- login 1 {
    --     request {
    --         username 0 : string
    --         password 1 : string
    --     }
    --     response {
    --         ok 0 : boolean
    --         token 1 : string
    --     }
    -- }
]]

-- Server to Client messages
proto.s2c = sprotoparser.parse [[
    .package {
        type 0 : integer
        session 1 : integer
    }

    -- Add your S2C messages here
    -- Example:
    -- heartbeat 1 {}
    -- kick 2 {
    --     reason 0 : string
    -- }
]]

return proto
EOF

# Update proto loader if exists
LOADER_FILE="$PROJECT/service/protoloader.lua"
if [ -f "$LOADER_FILE" ]; then
    # Check if already includes this proto
    if ! grep -q "$PROTO_NAME" "$LOADER_FILE"; then
        # Add require statement after local skynet line
        sed -i "/local skynet = require \"skynet\"/a\\\\nlocal $PROTO_NAME = require \"proto.$PROTO_NAME\"" "$LOADER_FILE"
        echo "  Updated: $LOADER_FILE"
    fi
fi

echo "Protocol created: $PROTO_FILE"
echo ""
echo "Next steps:"
echo "  1. Edit $PROTO_FILE to define your messages"
echo "  2. Update protoloader.lua to load the protocol"
echo "  3. Use sprotoloader.load(index) in your services"
echo ""
echo "Example usage in service:"
echo "  local proto = sprotoloader.load(1)"
echo "  local msg = proto:encode(\"login\", { username=\"test\", password=\"123\" })"
