local H = require("tests.harness")
local cultivation = require("game.cultivation.cultivation")
local paths = require("game.cultivation.paths")
local capability = require("game.cultivation.capability")
local serial = require("engine.serial")

local C = cultivation
local Path = paths.Path
local Cap = capability.Capability
local Level = capability.Level

local function deep_copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, val in pairs(v) do out[k] = deep_copy(val) end
  return out
end

H.test("new cultivation", function()
  local c = C.new()
  H.eq(c.rank, C.MinRank, "rank")
  H.eq(c.qi, C.BaseQi, "qi")
  H.eq(c.cap, C.BaseQi, "cap")
  H.truthy(c:valid_rank())
  H.falsy(c.sky.entered)
  for _, p in ipairs(paths.AllPaths) do
    H.eq(c.paths:get(p), 0, "path start")
  end
  H.eq(c.time, 0, "time")
end)

H.test("valid rank range", function()
  for rank = 1, 10 do
    local c = C.new()
    c.rank = rank
    H.truthy(c:valid_rank(), "rank " .. rank)
  end
end)

H.test("invalid rank handling", function()
  local c = C.new()
  c.rank = 0
  H.falsy(c:valid_rank())
  c.rank = 11
  H.falsy(c:valid_rank())
  H.eq(C.advancement_for(11), 900)
end)

H.test("path initialization", function()
  local c = C.new()
  H.eq(c.paths:sum(), 0)
  for _, p in ipairs(paths.AllPaths) do
    H.truthy(paths.valid(p))
  end
  H.falsy(paths.valid(-1))
  H.falsy(paths.valid(99))
end)

H.test("path development independent of rank", function()
  local a = C.new()
  local b = C.new()
  a.rank = 7
  b.rank = 7
  local wa = select(1, a:develop_path(Path.Strength, 120))
  local wb = select(1, b:develop_path(Path.Strength, 120))
  H.eq(wa, 120)
  H.eq(wb, 120)
  H.eq(a.paths.strength, b.paths.strength)
  H.neq(a.paths.strength, 0)
  H.eq(a.rank, 7)
  H.eq(b.rank, 7)
end)

H.test("independent single path growth", function()
  local c = C.new()
  c:develop_path(Path.Wisdom, 60)
  H.eq(c.paths.wisdom, 60)
  for _, p in ipairs(paths.AllPaths) do
    if p ~= Path.Wisdom then
      H.eq(c.paths:get(p), 0)
    end
  end
end)

H.test("multiple path development", function()
  local c = C.new()
  c:develop_path(Path.Strength, 100)
  c:develop_path(Path.Defence, 50)
  c:develop_path(Path.Healing, 25)
  H.eq(c.paths.strength, 100)
  H.eq(c.paths.defence, 50)
  H.eq(c.paths.healing, 25)
  H.eq(c.paths.wisdom + c.paths.refinement + c.paths.information, 0)
end)

H.test("qi resource consumption", function()
  local c = C.new()
  local start = c.qi
  c:develop_path(Path.Information, 200)
  H.eq(c.qi, start - 200)
  local _, err = c:develop_path(Path.Information, start)
  H.eq(err, C.ErrQiExhausted)
  H.eq(c.paths.information, 200)
end)

H.test("breathe converts qi to cultivation time", function()
  local c = C.new()
  local beforeQi = c.qi
  local beforeCap = c.cap
  local beforeTime = c.time
  local gain, changed, err = c:breathe()
  H.falsy(err)
  H.truthy(changed)
  H.eq(gain, C.BreatheTimeGain)
  H.eq(c.qi, beforeQi - C.BreatheCostPer)
  H.eq(c.cap, beforeCap + C.BreatheTimeGain)
  H.eq(c.time, beforeTime + C.BreatheTimeGain)
end)

H.test("advance consumes capacity", function()
  local c = C.new()
  while c.rank < 5 do
    c:set_cap_for_rank(c.rank)
    local need = c:advancement()
    local from = c.rank
    local spent, rank, err = c:advance()
    H.falsy(err)
    H.eq(rank, from + 1)
    H.eq(spent, need)
  end
  H.eq(c.rank, 5)
end)

H.test("advance requires sufficient capacity", function()
  local c = C.new()
  c.cap = 80
  local before = deep_copy(c)
  local spent, rank, err = c:advance()
  H.falsy(err)
  H.eq(spent, 0)
  H.eq(rank, 1)
  H.deep(c, before, "failed advance mutated state")
end)

H.test("rank nine gate blocks rank ten", function()
  local c = C.new()
  while c.rank < 9 do
    c:set_cap_for_rank(c.rank)
    local _, _, err = c:advance()
    H.falsy(err)
  end
  H.eq(c.rank, 9)
  c.cap = 900
  local spent, rank, err = c:advance()
  H.eq(err, C.ErrTimeLocked)
  H.eq(spent, 0)
  H.eq(rank, 9)
end)

H.test("rank ten reached after temporal mystery", function()
  local c = C.new()
  while c.rank < 9 do
    c:set_cap_for_rank(c.rank)
    local _, _, err = c:advance()
    H.falsy(err)
  end
  c:unlock_temporal_mystery()
  H.truthy(c.sky.entered)
  c.cap = 900
  local spent, rank, err = c:advance()
  H.falsy(err)
  H.eq(spent, 900)
  H.eq(rank, 10)
  c:set_cap_for_rank(10)
  local _, _, err2 = c:advance()
  H.truthy(err2, "rank 10 must not advance")
end)

H.test("breathe capped by max qi cap", function()
  local c = C.new()
  while true do
    local _, changed, err = c:breathe()
    if err == C.ErrCapReached then break end
    H.falsy(err)
    H.truthy(changed)
  end
  H.eq(c.cap, C.MaxQiCap)
  local _, _, err = c:breathe()
  H.eq(err, C.ErrCapReached)
end)

H.test("advancement costs scale with rank", function()
  local want = { 100, 200, 300, 400, 500, 600, 700, 800, 900, 900 }
  for rank = 1, 10 do
    H.eq(C.advancement_for(rank), want[rank], "rank " .. rank)
  end
end)

H.test("distinct path distributions preserved", function()
  local strong = C.new()
  strong.rank = 5
  strong:develop_path(Path.Strength, 900)
  strong:develop_path(Path.Information, 40)

  local wise = C.new()
  wise.rank = 5
  wise:develop_path(Path.Strength, 40)
  wise:develop_path(Path.Information, 900)

  H.eq(strong.rank, wise.rank)
  H.truthy(strong.paths.strength >= 800)
  H.truthy(strong.paths.information <= 100)
  H.truthy(wise.paths.information >= 800)
  H.truthy(wise.paths.strength <= 100)
  H.neq(strong.paths.strength, wise.paths.strength)
  H.neq(strong.paths.information, wise.paths.information)
  H.eq(strong.paths:sum(), wise.paths:sum())
end)

H.test("serialization round trip", function()
  local c = C.new()
  c.rank = 6
  c:develop_path(Path.Strength, 120)
  c:develop_path(Path.Information, 60)
  for _ = 1, 3 do c:breathe() end
  c:unlock_temporal_mystery()

  local data = serial.marshal(c)
  local out = C.new()
  serial.unmarshal(data, out)
  H.eq(out.rank, 6)
  H.eq(out.paths.strength, 120)
  H.eq(out.paths.information, 60)
  H.truthy(out.sky.entered)
  H.deep(out, c, "round trip mismatch")
end)

H.test("deterministic progression", function()
  local function run(seq)
    local c = C.new()
    for _, f in ipairs(seq) do f(c) end
    return c
  end
  local seq = {
    function(c) c:breathe() end,
    function(c) c:develop_path(Path.Strength, 80) end,
    function(c) c:breathe() end,
    function(c) c:develop_path(Path.Healing, 30) end,
    function(c) c:set_cap_for_rank(c.rank); c:advance() end,
    function(c) c:breathe() end,
  }
  H.deep(run(seq), run(seq))
end)

H.test("qi never goes negative", function()
  local c = C.new()
  c.qi = 0
  local _, _, err = c:breathe()
  H.eq(err, C.ErrQiExhausted)
  H.truthy(c.qi >= 0)
  local _, err2 = c:develop_path(Path.Strength, 10)
  H.eq(err2, C.ErrQiExhausted)
  H.truthy(c.qi >= 0)
end)

H.test("non finite development rejected", function()
  local c = C.new()
  local bad = { 0 / 0, math.huge, -math.huge, -5 }
  for _, v in ipairs(bad) do
    local _, err = c:develop_path(Path.Strength, v)
    H.truthy(err, "develop with " .. tostring(v) .. " should fail")
  end
  H.eq(c.paths.strength, 0)
end)

H.test("capability query basic", function()
  local c = C.new()
  H.eq(c:capability_level(Path.Strength), Level.Blocked)
  H.eq(c:capability_level_for(Cap.PhysicalForce), Level.Blocked)
  H.falsy(c:can_perform(Cap.PhysicalForce))
  c:develop_path(Path.Strength, 25)
  H.eq(c:capability_level(Path.Strength), Level.Basic)
  H.truthy(c:can_perform(Cap.PhysicalForce))
  H.eq(c:capability_level_for(Cap.Offense), Level.Basic)
end)

H.test("capability levels scale", function()
  local c = C.new()
  local devs = { 10, 25, 65, 135, 250, 420 }
  local wants = { Level.Blocked, Level.Basic, Level.Practiced, Level.Advanced, Level.Expert, Level.Master }
  for i = 1, #devs do
    c.paths:set(Path.Defence, devs[i])
    H.eq(c:capability_level(Path.Defence), wants[i], "defence " .. devs[i])
  end
end)

H.test("capability independence", function()
  local c = C.new()
  c:develop_path(Path.Wisdom, 300)
  H.eq(c:capability_level_for(Cap.Strategy), Level.Expert)
  H.eq(c:capability_level_for(Cap.PhysicalForce), Level.Blocked)
end)

H.test("case A rank six strong", function()
  local c = C.new()
  c.rank = 6
  c:develop_path(Path.Strength, 500)
  c:develop_path(Path.Defence, 300)
  c:develop_path(Path.Information, 10)
  H.eq(c:capability_level_for(Cap.Offense), Level.Master)
  H.eq(c:capability_level_for(Cap.Survivability), Level.Expert)
  H.eq(c:capability_level_for(Cap.Discovery), Level.Blocked)
  H.eq(c.rank, 6)
end)

H.test("case B rank six informed", function()
  local c = C.new()
  c.rank = 6
  c:develop_path(Path.Information, 500)
  c:develop_path(Path.Wisdom, 300)
  c:develop_path(Path.Strength, 10)
  H.eq(c:capability_level_for(Cap.Discovery), Level.Master)
  H.eq(c:capability_level_for(Cap.Offense), Level.Blocked)
  H.eq(c:capability_level_for(Cap.Strategy), Level.Expert)
end)

H.test("rank seven weak paths does not auto win", function()
  local weak = C.new()
  weak.rank = 7
  local strong = C.new()
  strong.rank = 6
  strong:develop_path(Path.Strength, 320)
  strong:develop_path(Path.Defence, 320)
  strong:develop_path(Path.Healing, 120)

  local function compare(a, b)
    local as = a.paths.strength + 2 * a.paths.defence
    local bs = b.paths.strength + 2 * b.paths.defence
    if as > bs then return 1 elseif as < bs then return -1 else return 0 end
  end

  H.eq(weak:capability_level_for(Cap.Offense), Level.Blocked)
  H.eq(strong:capability_level_for(Cap.Offense), Level.Expert)
  H.truthy(compare(weak, strong) < 0)
end)

H.test("action lifecycle", function()
  local c = C.new()
  H.falsy(c.act.active)
  H.falsy(c:start_action())
  H.truthy(c.act.active)
  local gain, err = c:action_step()
  H.falsy(err)
  H.eq(gain, C.ActionTimePerTick)
  H.eq(c.qi, C.BaseQi - C.ActionQiPerTick)
  H.eq(c.act.gain, C.ActionTimePerTick)
end)

H.test("action consumes qi each tick", function()
  local c = C.new()
  c:start_action()
  for _ = 1, 5 do c:action_step() end
  H.eq(c.qi, C.BaseQi - 5 * C.ActionQiPerTick)
end)

H.test("action caps gain per step", function()
  local c = C.new()
  c:start_action()
  while true do
    local _, err = c:action_step()
    if err == C.ErrNoProgress then break end
    H.falsy(err)
  end
  H.eq(c.act.gain, 100)
  H.truthy(c.act.active)
end)

H.test("action exhaust qi", function()
  local c = C.new()
  c.qi = 4.0
  c:start_action()
  for i = 0, 1 do
    local _, err = c:action_step()
    H.falsy(err, "step " .. i)
  end
  local _, err = c:action_step()
  H.eq(err, C.ErrQiExhausted)
end)

H.test("action respects rank gate", function()
  local c = C.new()
  while c.rank < 9 do
    c:set_cap_for_rank(c.rank)
    local _, _, err = c:advance()
    H.falsy(err)
  end
  c:set_cap_for_rank(9)
  c:start_action()
  for _ = 1, 50 do
    local _, err = c:action_step()
    if err == C.ErrNoProgress then break end
    H.falsy(err)
  end
  local _, rank, err = c:action_complete()
  H.eq(rank, 9)
  H.eq(err, C.ErrTimeLocked)
end)

H.test("action rank up and gain reset", function()
  local c = C.new()
  c:set_cap_for_rank(1)
  c:start_action()
  while true do
    local _, err = c:action_step()
    if err == C.ErrNoProgress then break end
    H.falsy(err)
    if c.act.gain == c:advancement() then break end
  end
  local _, rank, err = c:action_complete()
  H.falsy(err)
  H.eq(rank, 2)
  H.eq(c.act.gain, 0)
end)

H.test("action dead rank rejected", function()
  local c = C.new()
  c.rank = 0
  H.eq(c:start_action(), C.ErrRankOutOfRange)
  local _, err = c:action_step()
  H.eq(err, C.ErrRankOutOfRange)
end)

H.test("debug capture read only", function()
  local c = C.new()
  c.rank = 4
  c:develop_path(Path.Strength, 100)
  local before = deep_copy(c)
  local d = c:debug_capture()
  H.deep(c, before, "DebugCapture mutated state")
  H.eq(d.rank, 4)
  H.eq(d.qi, before.qi)
  H.eq(d.qi_max, C.MaxQiCap)
  H.eq(d.paths.strength, 100)
  local progress, need = c:rank_progress()
  H.eq(d.progress, progress)
  H.eq(d.need, need)
end)

H.test("debug capture complete", function()
  local c = C.new()
  local d = c:debug_capture()
  H.eq(d.rank, C.MinRank)
  H.eq(d.need, 100)
  H.falsy(d.temporal_open)
  H.falsy(d.acting)
end)