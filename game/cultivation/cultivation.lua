local paths = require("game.cultivation.paths")
local capability = require("game.cultivation.capability")
local events = require("game.cultivation.events")
local debug = require("game.cultivation.debug")

local M = {}

M.MinRank = 1
M.MaxRank = 10

M.BaseQi = 1000.0
M.MaxQiCap = 10000.0
M.BreatheTimeGain = 200
M.BreatheCostPer = 1.0
M.ActionDuration = 60
M.ActionQiPerTick = 1.5
M.ActionTimePerTick = 20

M.ErrRankOutOfRange = "cultivation: rank out of range"
M.ErrQiExhausted = "cultivation: not enough qi"
M.ErrCapReached = "cultivation: capacity cap reached"
M.ErrNoMaterial = "cultivation: no material to develop"
M.ErrNoProgress = "cultivation: insufficient progress"
M.ErrTimeLocked = "cultivation: temporal mystery not resolved"

local Path = paths.Path

local Cultivation = {}
Cultivation.__index = Cultivation

function M.new()
  return setmetatable({
    rank = M.MinRank,
    paths = paths.new_set(),
    qi = M.BaseQi,
    cap = M.BaseQi,
    time = 0,
    sky = { entered = false },
    act = { active = false, gain = 0 },
  }, Cultivation)
end

function Cultivation:__deserialize(state)
  self.rank = state.rank
  self.paths = paths.set_from_table(state.paths)
  self.qi = state.qi
  self.cap = state.cap
  self.time = state.time or 0
  self.sky = state.sky or { entered = false }
  self.act = state.act or { active = false, gain = 0 }
end

function Cultivation:clone()
  local out = M.new()
  out.rank = self.rank
  out.paths = paths.set_from_table(self.paths)
  out.qi = self.qi
  out.cap = self.cap
  out.time = self.time
  out.sky = { entered = self.sky.entered }
  out.act = { active = self.act.active, gain = self.act.gain }
  return out
end

function Cultivation:valid_rank()
  return self.rank >= M.MinRank and self.rank <= M.MaxRank
end

function Cultivation:advancement()
  return M.advancement_for(self.rank)
end

function Cultivation:next_rank()
  local r = self.rank
  if r < M.MinRank then
    r = M.MinRank
  end
  if r >= M.MaxRank then
    return r
  end
  if r == M.MaxRank - 1 and not self.sky.entered then
    return r
  end
  return r + 1
end

function Cultivation:rank_progress()
  local need = self:advancement()
  local progress = math.min(1.0, self.cap / need)
  return progress, need
end

function Cultivation:breathe()
  if self.cap >= M.MaxQiCap then
    return 0, false, M.ErrCapReached
  end
  if self.qi < M.BreatheCostPer then
    self.qi = math.max(0, self.qi)
    return 0, false, M.ErrQiExhausted
  end
  local gain = M.BreatheTimeGain
  if self.cap + gain > M.MaxQiCap then
    gain = math.floor(M.MaxQiCap - self.cap)
  end
  self.qi = self.qi - M.BreatheCostPer
  self.cap = self.cap + gain
  self.time = self.time + gain
  return gain, true, nil
end

function Cultivation:action_max()
  return M.advancement_for(self.rank)
end

function Cultivation:action_step()
  if not self:valid_rank() then
    return 0, M.ErrRankOutOfRange
  end
  if self.qi < M.ActionQiPerTick then
    self.qi = 0
    return 0, M.ErrQiExhausted
  end
  if self.cap >= M.MaxQiCap then
    return 0, M.ErrCapReached
  end
  self.qi = self.qi - M.ActionQiPerTick
  local gain = M.ActionTimePerTick
  local max = self:action_max()
  if self.act.gain + gain > max then
    gain = max - self.act.gain
  end
  if gain == 0 then
    return 0, M.ErrNoProgress
  end
  self.act.gain = self.act.gain + gain
  return gain, nil
end

function Cultivation:action_complete()
  local to = self:next_rank()
  if to == self.rank then
    return 0, self.rank, M.ErrTimeLocked
  end
  local need = self:advancement()
  if self.act.gain < need then
    return 0, self.rank, M.ErrNoProgress
  end
  self.cap = self.cap - need
  self.time = self.time + need
  self.rank = to
  self.act.gain = self.act.gain - need
  self.act.active = false
  return need, self.rank, nil
end

function Cultivation:start_action()
  if not self:valid_rank() then
    return M.ErrRankOutOfRange
  end
  if self.qi <= 0 then
    return M.ErrQiExhausted
  end
  if self.cap >= M.MaxQiCap then
    return M.ErrCapReached
  end
  self.act.active = true
  return nil
end

function Cultivation:advance()
  if self.cap <= 0 then
    return 0, self.rank, M.ErrNoProgress
  end
  local next_rank = self:next_rank()
  if next_rank == self.rank then
    return 0, self.rank, M.ErrTimeLocked
  end
  local need = self:advancement()
  if self.cap < need then
    return 0, self.rank, nil
  end
  local amount = math.floor(math.floor(self.cap) / need)
  local spent = amount * need
  self.cap = self.cap - spent
  self.time = self.time + spent
  self.rank = next_rank
  return spent, self.rank, nil
end

function Cultivation:spend_qi(amount)
  if amount <= 0 or amount ~= amount or amount == math.huge or amount == -math.huge then
    return M.ErrNoMaterial
  end
  if self.qi < amount then
    return M.ErrQiExhausted
  end
  self.qi = self.qi - amount
  return nil
end

function Cultivation:develop_path(path, amount)
  local err = self:spend_qi(amount)
  if err then
    return 0, err
  end
  self.paths:add(path, amount)
  return amount, nil
end

function Cultivation:debug_capture()
  local progress, need = self:rank_progress()
  return debug.new_state(
    self.rank,
    self.qi,
    M.MaxQiCap,
    self.cap,
    self.paths,
    self.time,
    progress,
    need,
    self.act.active,
    self.act.gain,
    self:action_max(),
    self.sky.entered
  )
end

function Cultivation:unlock_temporal_mystery()
  self.sky.entered = true
end

function Cultivation:set_cap_for_rank(rank)
  if rank < M.MinRank or rank > M.MaxRank then
    return M.ErrRankOutOfRange
  end
  self.cap = M.advancement_for(rank)
  return nil
end

function Cultivation:developed_sum()
  return self.paths:sum()
end

function Cultivation:cultivation_info()
  return self.rank, self.paths
end

function M.advancement_for(rank)
  if rank < M.MinRank then
    rank = M.MinRank
  end
  if rank > M.MaxRank - 1 then
    rank = M.MaxRank - 1
  end
  return rank * 100
end

function Cultivation:capability_level(path)
  return capability.level_for(self.paths:get(path), path)
end

function Cultivation:capability_level_for(cap)
  return capability.for_cultivation(self, cap)
end

function Cultivation:can_perform(cap)
  return self:capability_level_for(cap) >= capability.Level.Basic
end

function Cultivation:baseline_capability(path)
  return self:capability_level(path)
end

function Cultivation:capability_snapshot()
  local out = {}
  for _, cap in ipairs(capability.AllCapabilities) do
    out[cap] = self:capability_level_for(cap)
  end
  return out
end

M.Path = Path
M.Capability = capability.Capability
M.CapabilityLevel = capability.Level
M.PathSet = paths

return M