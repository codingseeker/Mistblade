local H = require("tests.harness")
local event = require("engine.event")

H.test("event delivers handlers in subscription order", function()
  local b = event.new()
  local got = {}
  for _, v in ipairs({ 1, 2, 3 }) do
    b:subscribe(function() got[#got + 1] = v end)
  end
  b:emit(42)
  H.deep(got, { 1, 2, 3 })
end)

H.test("event passes the emitted value through", function()
  local b = event.new()
  local received
  b:subscribe(function(e) received = e end)
  b:emit({ tick = 7 })
  H.eq(received.tick, 7)
end)

H.test("event emit with no handlers is a noop", function()
  event.new():emit(42)
end)

H.test("event tracks handler count", function()
  local b = event.new()
  b:subscribe(function() end)
  b:subscribe(function() end)
  H.eq(b:len(), 2)
end)

return H