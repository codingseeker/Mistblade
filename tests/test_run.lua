local H = require("tests.harness")
local config = require("engine.config")
local input = require("engine.input")
local run = require("engine.run.engine")

local function fake_game()
  local f = {
    ticks = 0,
    last_dt = nil,
    dts = {},
    shutdowns = 0,
    init_calls = 0,
    init_err = nil,
    draw_canvas = nil,
    last_input = nil,
  }
  function f:init(_) self.init_calls = self.init_calls + 1; return self.init_err end
  function f:update(dt, st)
    self.ticks = self.ticks + 1
    self.last_dt = dt
    self.dts[#self.dts + 1] = dt
    self.last_input = st
    return nil
  end
  function f:draw(c) self.draw_canvas = c end
  function f:shutdown() self.shutdowns = self.shutdowns + 1 end
  return f
end

local function must_new(cfg)
  local e, err = run.new(cfg)
  H.falsy(err)
  return e
end

H.test("new engine", function()
  local e = must_new(config.default())
  H.truthy(e.clock)
  H.eq(e.config.ticks_per_second, 60)
  H.near(e.fixed_dt, 1 / 60)
end)

H.test("new rejects non positive tick rate", function()
  for _, tps in ipairs({ 0, -60 }) do
    local cfg = config.default()
    cfg.ticks_per_second = tps
    local e, err = run.new(cfg)
    H.falsy(e)
    H.truthy(err)
  end
end)

H.test("consume ticks partial exact many", function()
  local e = must_new(config.default())
  e.accumulator = e.fixed_dt - 0.001
  H.eq(e:consume_ticks(), 0)
  H.near(e.accumulator, e.fixed_dt - 0.001)
  e.accumulator = e.fixed_dt
  H.eq(e:consume_ticks(), 1)
  H.eq(e.accumulator, 0)
  e.accumulator = e.fixed_dt * 5.5
  H.eq(e:consume_ticks(), 5)
  H.near(e.accumulator, e.fixed_dt * 0.5)
end)

H.test("step frame fires one tick", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  H.falsy(e:step_frame(e.fixed_dt))
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
  H.eq(f.last_dt, e.fixed_dt)
end)

H.test("step frame catches up multiple ticks", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  H.falsy(e:step_frame(e.fixed_dt * 3.5))
  H.eq(f.ticks, 3)
  H.near(e.accumulator, e.fixed_dt * 0.5)
end)

H.test("step frame paused does not tick", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  e.clock:pause()
  H.falsy(e:step_frame(e.fixed_dt * 100))
  H.eq(f.ticks, 0)
  H.eq(e.clock.ticks, 0)
  H.eq(e.accumulator, 0)
end)

H.test("step frame resume continues", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  e.clock:pause()
  e:step_frame(e.fixed_dt)
  e.clock:resume()
  H.falsy(e:step_frame(e.fixed_dt))
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
end)

H.test("run one tick advances clock and even when paused", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  H.falsy(e:run_one_tick())
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
  e.clock:pause()
  H.falsy(e:run_one_tick())
  H.eq(f.ticks, 2)
  H.eq(e.clock.ticks, 2)
end)

H.test("request step flags once", function()
  local e = must_new(config.default())
  e:request_step()
  H.truthy(e.step_req)
  e:request_step()
  H.truthy(e.step_req)
end)

H.test("single step advances exactly one tick", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  e:request_step()
  e.accumulator = 5.0
  H.falsy(e:advance(e.fixed_dt * 10))
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
  H.eq(e.accumulator, 0)
  H.falsy(e.step_req)
end)

H.test("single step while paused", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  e.clock:pause()
  e:request_step()
  H.falsy(e:advance(e.fixed_dt * 10))
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
  H.falsy(e.step_req)
end)

H.test("request step idempotent", function()
  local e = must_new(config.default())
  e:request_step()
  e:request_step()
  local f = fake_game()
  e.game = f
  H.falsy(e:advance(e.fixed_dt))
  H.eq(f.ticks, 1)
end)

H.test("simulation independent of render rate", function()
  local cfg = config.default()
  cfg.ticks_per_second = 8
  local rates = { 1 / 2, 1 / 4, 1 / 8, 1 / 16, 1 / 32 }
  local baseline = 0
  for _, delta in ipairs(rates) do
    local e = must_new(cfg)
    local f = fake_game()
    e.game = f
    local frames = math.floor(1.0 / delta)
    for _ = 1, frames do
      H.falsy(e:step_frame(delta))
    end
    if baseline == 0 then baseline = f.ticks end
    H.eq(f.ticks, baseline)
    H.eq(e.clock.ticks, baseline)
  end
  H.eq(baseline, 8)
end)

H.test("simulation advances only via fixed timestep", function()
  local cfg = config.default()
  cfg.ticks_per_second = 60
  local e = must_new(cfg)
  local f = fake_game()
  e.game = f
  for _, d in ipairs({ 1 / 40, 1 / 200, 1 / 90, 0.001, 1 / 1000, 1 / 10 }) do
    H.falsy(e:step_frame(d))
  end
  H.truthy(f.ticks > 0)
  for i = 1, #f.dts do
    H.eq(f.dts[i], e.fixed_dt, "tick " .. i)
  end
  H.eq(e.clock.ticks, f.ticks)
end)

H.test("pause prevents simulation updates", function()
  local cfg = config.default()
  cfg.ticks_per_second = 60
  local e = must_new(cfg)
  local f = fake_game()
  e.game = f
  e.clock:pause()
  H.falsy(e:step_frame(1.0))
  H.eq(f.ticks, 0)
  H.eq(e.clock.ticks, 0)
  H.eq(e.accumulator, 0)
  e.clock:resume()
  H.falsy(e:step_frame(e.fixed_dt))
  H.eq(f.ticks, 1)
  H.eq(e.clock.ticks, 1)
end)

H.test("input reaches game and persists", function()
  local e = must_new(config.default())
  local f = fake_game()
  e.game = f
  e.input:set_held(input.Key.W, true)
  e.input:set_held(input.Key.Space, true)
  H.falsy(e:run_one_tick())
  H.eq(f.ticks, 1)
  H.truthy(f.last_input)
  H.eq(f.last_input, e.input)
  H.truthy(f.last_input:is_held(input.Key.W))
  H.truthy(f.last_input:is_held(input.Key.Space))

  e.input:set_held(input.Key.Left, true)
  for _ = 1, 3 do H.falsy(e:run_one_tick()) end
  H.eq(f.last_input, e.input)
  H.truthy(f.last_input:is_held(input.Key.Left))
end)