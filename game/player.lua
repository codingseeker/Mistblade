local cultivation = require("game.cultivation.cultivation")

local M = {}

local State = {
  Idle = "idle",
  Moving = "moving",
  Attacking = "attacking",
  Dodging = "dodging",
  TakingDamage = "taking_damage",
  Dead = "dead",
}

M.State = State

local Player = {}
Player.__index = Player

function M.new(id, name)
  return setmetatable({
    id = id,
    name = name,
    alive = true,
    state = State.Idle,
    hp = 100,
    max_hp = 100,
    stamina = 100,
    max_stamina = 100,
    strength = 10,
    agility = 10,
    defense = 5,
    attack_cooldown = 0,
    dodge_cooldown = 0,
    cult = cultivation.new(),
  }, Player)
end

function Player:cultivation()
  return self.cult
end

function Player:copy_cultivation()
  return self.cult:clone()
end

function Player:cultivation_info()
  return self.cult.rank, self.cult.paths
end

function Player:set_state(s)
  if s == nil then return end
  if s ~= State.Idle and s ~= State.Moving and s ~= State.Attacking and s ~= State.Dodging and s ~= State.TakingDamage and s ~= State.Dead then
    return false
  end
  if self.state == State.Dead and s ~= State.Dead then
    return false
  end
  self.state = s
  return true
end

function Player:is_movable()
  return self.alive and self.state ~= State.Attacking and self.state ~= State.Dodging and self.state ~= State.TakingDamage
end

function Player:can_attack()
  return self.alive and self.state == State.Idle or self.state == State.Moving
end

function Player:can_dodge()
  return self.alive and (self.state == State.Idle or self.state == State.Moving) and self.dodge_cooldown <= 0
end

function Player:apply_damage(dmg)
  local taken = dmg - self.defense
  if taken < 0 then taken = 0 end
  self.hp = self.hp - taken
  if self.hp <= 0 then
    self.hp = 0
    self.alive = false
    self.state = State.Dead
  else
    self.state = State.TakingDamage
  end
  return taken
end

function Player:heal(amount)
  if not self.alive or amount <= 0 then return end
  self.hp = math.min(self.max_hp, self.hp + amount)
  if self.state == State.TakingDamage then
    self.state = State.Idle
  end
end

function Player:__deserialize(state)
  self.id = state.id
  self.name = state.name
  self.alive = state.alive or false
  self.state = state.state or (self.alive and State.Idle or State.Dead)
  self.hp = state.hp or self.hp or 100
  self.max_hp = state.max_hp or self.max_hp or 100
  self.stamina = state.stamina or self.stamina or 100
  self.max_stamina = state.max_stamina or self.max_stamina or 100
  self.strength = state.strength or self.strength or 10
  self.agility = state.agility or self.agility or 10
  self.defense = state.defense or self.defense or 5
  self.attack_cooldown = state.attack_cooldown or 0
  self.dodge_cooldown = state.dodge_cooldown or 0
  self.cult = cultivation.new()
  if state.cult then
    self.cult:__deserialize(state.cult)
  end
end

return M