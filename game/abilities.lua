local paths = require("game.cultivation.paths")
local capability = require("game.cultivation.capability")

local M = {}

local P = paths.Path
local C = capability.Capability
local L = capability.Level

M.Definitions = {
  { key = 1, id = "spirit_palm", name = "Spirit Palm", path = P.Strength,
    cap = C.Offense, qi = 25, cooldown = 0.7, kind = "strike" },
  { key = 2, id = "jade_ward", name = "Jade Ward", path = P.Defence,
    cap = C.Defence, qi = 30, cooldown = 6.0, kind = "ward", duration = 5.0 },
  { key = 3, id = "insight", name = "Insight", path = P.Wisdom,
    cap = C.Deduction, qi = 20, cooldown = 3.0, kind = "reveal", duration = 6.0 },
  { key = 4, id = "refine", name = "Refine Essence", path = P.Refinement,
    cap = C.MaterialRefine, qi = 40, cooldown = 4.0, kind = "refine", gain = 15 },
  { key = 5, id = "mend", name = "Mend", path = P.Healing,
    cap = C.Treatment, qi = 35, cooldown = 5.0, kind = "heal", amount = 30 },
  { key = 6, id = "spirit_sense", name = "Spirit Sense", path = P.Information,
    cap = C.Sensing, qi = 15, cooldown = 8.0, kind = "sense", duration = 8.0 },
}
local Abilities = {}
Abilities.__index = Abilities

function M.new(game)
  local self = setmetatable({
    game = game,
    cooldowns = {},
  }, Abilities)
  for _, def in ipairs(M.Definitions) do
    self.cooldowns[def.id] = 0
  end
  return self
end

function Abilities:defs()
  return M.Definitions
end

function Abilities:def_at(index)
  return M.Definitions[index]
end

function Abilities:cultivation()
  return self.game:cultivation()
end

function Abilities:unlocked(def)
  local cult = self:cultivation()
  return capability.for_cultivation(cult, def.cap) >= L.Basic
end

function Abilities:remaining(def)
  return self.cooldowns[def.id] or 0
end

function Abilities:ratio(def)
  if def.cooldown <= 0 then
    return 0
  end
  return self:remaining(def) / def.cooldown
end

function Abilities:update(dt)
  for id, v in pairs(self.cooldowns) do
    if v > 0 then
      local nv = v - dt
      self.cooldowns[id] = nv > 0 and nv or 0
    end
  end
end

function M.strike_damage(cult)
  return 8 + math.floor(cult.paths:get(P.Strength) / 12)
end


function Abilities:trigger(index)
  local def = M.Definitions[index]
  if not def then
    return nil, "unknown ability"
  end
  if self:remaining(def) > 0 then
    return nil, "recharging"
  end
  if not self:unlocked(def) then
    return nil, string.format("%s path not yet opened", paths.name(def.path))
  end
  local cult = self:cultivation()
  if cult.qi < def.qi then
    return nil, "not enough qi"
  end
  cult:spend_qi(def.qi)
  self.cooldowns[def.id] = def.cooldown
  return def
end

return M