local H = require("tests.harness")
local input = require("engine.input")

H.test("input new state is not held", function()
  local s = input.new_state()
  H.falsy(s:is_held(input.Key.W))
  H.falsy(s:is_held(input.Key.Space))
end)

H.test("input set and clear held keys", function()
  local s = input.new_state()
  s:set_held(input.Key.W, true)
  H.truthy(s:is_held(input.Key.W))
  s:set_held(input.Key.W, false)
  H.falsy(s:is_held(input.Key.W))
  s:set_held(input.Key.W, true)
  s:set_held(input.Key.Space, true)
  s:clear()
  H.falsy(s:is_held(input.Key.W))
  H.falsy(s:is_held(input.Key.Space))
end)

H.test("input nil state is safe", function()
  H.falsy(input.State.is_held(nil, input.Key.W))
end)

return H