local M = {}

local CombatSystem = {}
CombatSystem.__index = CombatSystem

function M.new()
  return setmetatable({ attacks = {} }, CombatSystem)
end

function CombatSystem:register_attack(id, src, t, dmg, time)
  self.attacks[id] = { id = id, src = src, t = t, dmg = dmg, time = time, hits = {} }
  return true
end

function CombatSystem:hit(attack_id, target_id)
  local a = self.attacks[attack_id]
  if not a then return false end
  if a.hits[target_id] then return false end
  a.hits[target_id] = true
  return true
end

return M