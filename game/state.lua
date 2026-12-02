local clock = require("engine.clock")
local world = require("game.world.world")
local player = require("game.player")

local M = {}

local State = {}
State.__index = State

function M.new(w, p)
  return setmetatable({
    clock = clock.new(),
    world = w or world.new(),
    player = p or player.new(0, ""),
  }, State)
end

function State:__deserialize(state)
  self.clock = clock.new()
  if state.clock then
    self.clock.ticks = state.clock.ticks or 0
    self.clock.paused = state.clock.paused or false
  end
  self.world = world.new()
  self.world:__deserialize(state.world)
  self.player = player.new(0, "")
  self.player:__deserialize(state.player)
end

return M