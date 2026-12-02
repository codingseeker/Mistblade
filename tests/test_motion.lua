local H = require("tests.harness")
local motion = require("game.motion")

H.test("motion zero direction", function()
  local dx, dy = motion.delta(80, 1 / 60, 0, 0)
  H.eq(dx, 0)
  H.eq(dy, 0)
end)

H.test("motion cardinal scaled by dt", function()
  local dx, dy = motion.delta(80, 1 / 60, 1, 0)
  H.near(dx, 80 / 60)
  H.eq(dy, 0)
  local ux, uy = motion.delta(80, 1 / 60, 0, -1)
  H.eq(ux, 0)
  H.near(uy, -80 / 60)
end)

H.test("motion diagonal normalized", function()
  local dx, dy = motion.delta(80, 1, 1, 1)
  H.near(dx * dx + dy * dy, 80 * 80)
  H.near(dx, dy)
end)

H.test("motion frame-rate independence", function()
  local total = 1.0
  for _, dt in ipairs({ 1 / 60, 1 / 30, 1 / 120, 1 / 10 }) do
    local ticks = math.floor(total / dt)
    local dx = motion.delta(80, dt * ticks, 1, 0)
    H.near(dx, 80, 1e-9)
  end
end)