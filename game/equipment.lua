local M = {}

local Equipment = {}
Equipment.__index = Equipment

function M.new()
  return setmetatable({
    slots = {
      weapon = nil,
      armor = nil,
      accessory = nil,
    },
    effects = {
      str = 0,
      def = 0,
      agi = 0,
      hp = 0,
    },
  }, Equipment)
end

function Equipment:equip(slot, item)
  if self.slots[slot] == nil and slot ~= "weapon" and slot ~= "armor" and slot ~= "accessory" then
    return false
  end
  self.slots[slot] = item
  return true
end

function Equipment:unequip(slot)
  if not self.slots[slot] then
    return nil
  end
  local it = self.slots[slot]
  self.slots[slot] = nil
  return it
end

function Equipment:get(slot)
  return self.slots[slot]
end

function Equipment:stats()
  return self.effects
end

function Equipment:apply(base_str, base_def, base_agi, base_hp)
  local s = self.slots
  local str, def, agi, hp = base_str, base_def, base_agi, base_hp
  if s.weapon then
    if s.weapon.str then str = str + s.weapon.str end
    if s.weapon.dmg then str = str + (s.weapon.dmg or 0) end
  end
  if s.armor then
    if s.armor.def then def = def + s.armor.def end
  end
  if s.accessory then
    if s.accessory.agi then agi = agi + s.accessory.agi end
    if s.accessory.hp then hp = hp + s.accessory.hp end
  end
  return str, def, agi, hp
end

function Equipment:__deserialize(data)
  self.slots = data.slots or { weapon = nil, armor = nil, accessory = nil }
  self.effects = data.effects or { str = 0, def = 0, agi = 0, hp = 0 }
end

return M