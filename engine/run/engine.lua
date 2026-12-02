local clock = require("engine.clock")
local input = require("engine.input")

local M = {}

local Engine = {}
Engine.__index = Engine

function M.new(cfg, opts)
  if cfg == nil or (cfg.ticks_per_second or 0) <= 0 then
    local tps = cfg and cfg.ticks_per_second
    return nil, string.format("run: ticks_per_second must be positive, got %s", tostring(tps))
  end
  opts = opts or {}
  local e = setmetatable({
    config = cfg,
    clock = clock.new(),
    input = input.new_state(),
    log = opts.log,
    fixed_dt = 1.0 / cfg.ticks_per_second,
    accumulator = 0,
    step_req = false,
    game = nil,
    canvas = nil,
  }, Engine)
  if opts.on_tick then
    e.on_tick = opts.on_tick
  end
  return e
end

function Engine:request_step()
  self.step_req = true
end

function Engine:run_one_tick()
  if self.game then
    local err = self.game:update(self.fixed_dt, self.input)
    if err then
      return err
    end
  end
  self.clock:step()
  if self.on_tick then
    self.on_tick()
  end
  return nil
end

function Engine:consume_ticks()
  local n = 0
  while self.accumulator >= self.fixed_dt do
    self.accumulator = self.accumulator - self.fixed_dt
    n = n + 1
  end
  return n
end

function Engine:step_frame(frame_delta)
  if self.clock.paused then
    self.accumulator = 0
    return nil
  end
  self.accumulator = self.accumulator + frame_delta
  local n = self:consume_ticks()
  while n > 0 do
    local err = self:run_one_tick()
    if err then
      return err
    end
    if self.clock.paused then
      self.accumulator = 0
      break
    end
    n = n - 1
  end
  return nil
end

function Engine:advance(frame_delta)
  if self.step_req then
    self.step_req = false
    self.accumulator = 0
    return self:run_one_tick()
  end
  return self:step_frame(frame_delta)
end

function Engine:init(game)
  self.game = game
  if game and game.init then
    return game:init(self)
  end
  return nil
end

function Engine:shutdown()
  if self.game and self.game.shutdown then
    self.game:shutdown()
  end
end

return M