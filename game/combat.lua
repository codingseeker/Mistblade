local M = {}

local Combat = {}
Combat.__index = Combat

function M.new()
  return setmetatable({
    hits = {},
    last_hit = nil,
  }, Combat)
end

function Combat:register_attack(attack_id, source, target)
  if self.hits[attack_id] then
    return false
  end
  self.hits[attack_id] = { source = source, target = target, time = 0 }
  self.last_hit = attack_id
  return true
end

function Combat:has_hit(attack_id)
  return self.hits[attack_id] ~= nil
end

function Combat:consume_hit(attack_id)
  if self.hits[attack_id] then
    self.hits[attack_id] = nil
    return true
  end
  return false
end

return M