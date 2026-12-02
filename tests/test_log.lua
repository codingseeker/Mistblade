local H = require("tests.harness")
local log = require("engine.log")

local function buffer()
  local b = { chunks = {} }
  b.write = function(self, text)
    self.chunks[#self.chunks + 1] = text
  end
  return b
end

local function contents(b)
  return table.concat(b.chunks)
end

H.test("log accepts known levels", function()
  for _, level in ipairs({ "debug", "info", "warn", "error" }) do
    local l, err = log.new(level, buffer())
    H.truthy(l, "level " .. level .. " rejected: " .. tostring(err))
  end
end)

H.test("log rejects unknown level", function()
  local l, err = log.new("shout", buffer())
  H.falsy(l)
  H.truthy(err)
end)

H.test("log writes structured output and filters below threshold", function()
  local b = buffer()
  local l = log.new("debug", b)
  l:info("hello", "tick", 3)
  local out = contents(b)
  H.truthy(out:find("msg=hello", 1, true))
  H.truthy(out:find("tick=3", 1, true))

  local quiet = buffer()
  local error_only = log.new("error", quiet)
  error_only:info("hidden")
  H.eq(contents(quiet), "")
end)

return H