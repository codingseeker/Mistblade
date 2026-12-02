local H = require("tests.harness")
local serial = require("engine.serial")
local json = require("engine.json")

local Thing = {}
Thing.__index = Thing

function Thing.new(value)
  return setmetatable({ value = value }, Thing)
end

function Thing:__serialize()
  return { value = self.value }
end

function Thing:__deserialize(state)
  self.value = state.value
end

H.test("serial roundtrips a plain object", function()
  local data = serial.marshal({ count = 7, label = "gem" })
  local out = serial.unmarshal(data, {})
  H.eq(out.count, 7)
  H.eq(out.label, "gem")
end)

H.test("serial envelope carries the version", function()
  local env = json.decode(serial.marshal({ count = 1 }))
  H.eq(env.version, serial.VERSION)
  H.eq(env.state.count, 1)
end)

H.test("serial marshal is deterministic", function()
  H.eq(serial.marshal({ count = 9, label = "x" }), serial.marshal({ count = 9, label = "x" }))
end)

H.test("serial rejects version mismatch", function()
  local out, err = serial.unmarshal('{"version":999,"state":{}}', {})
  H.falsy(out)
  H.truthy(err)
end)

H.test("serial rejects invalid json", function()
  local out, err = serial.unmarshal("not json", {})
  H.falsy(out)
  H.truthy(err)
end)

H.test("serial invokes __serialize and __deserialize hooks", function()
  local data = serial.marshal(Thing.new(7))
  local restored = Thing.new(0)
  serial.unmarshal(data, restored)
  H.eq(restored.value, 7)
end)

H.test("serial returns raw state when no target is given", function()
  local state = serial.unmarshal(serial.marshal(Thing.new(3)))
  H.eq(state.value, 3)
end)

return H