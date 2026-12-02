local H = require("tests.harness")
local eid = require("engine.eid")

H.test("eid generate increments from one", function()
  local g = eid.new_generator()
  H.eq(g:generate(), 1)
  H.eq(g:generate(), 2)
  H.eq(g.NextID, 3)
end)

H.test("eid fresh generator starts at one", function()
  H.eq(eid.new_generator():generate(), 1)
end)

return H