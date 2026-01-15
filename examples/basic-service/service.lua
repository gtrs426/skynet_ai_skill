local skynet = require "skynet"

local CMD = {}

-- Simple counter example
local counter = 0

function CMD.add(n)
    counter = counter + (n or 1)
    return counter
end

function CMD.get()
    return counter
end

function CMD.reset()
    counter = 0
    return true
end

skynet.start(function()
    skynet.dispatch("lua", function(session, source, cmd, ...)
        local f = assert(CMD[cmd])
        skynet.ret(skynet.pack(f(...)))
    end)
    skynet.error("Basic service started")
end)
