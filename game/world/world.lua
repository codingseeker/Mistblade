local eid = require("engine.eid")
local event = require("engine.event")
local json = require("engine.json")
local collision = require("game.collision")

local M = {}

M.EntityCreated = "EntityCreated"
M.EntityDestroyed = "EntityDestroyed"
M.RegionTransitioned = "RegionTransitioned"
M.Interacted = "Interacted"

local World = {}
World.__index = World

function M.new()
  return setmetatable({
    regions = {},
    entities = {},
    obstacles = {},
    interactables = {},
    next_region_id = eid.new_generator(),
    next_entity_id = eid.new_generator(),
    next_obstacle_id = eid.new_generator(),
    next_interactable_id = eid.new_generator(),
  }, World)
end

function World:events()
  if self.bus == nil then
    self.bus = event.new()
  end
  return self.bus
end

function World:entity_events()
  return self:events()
end

function World:create_region(name)
  local id = self.next_region_id:generate()
  local region = { id = id, name = name, entities = {}, connections = {} }
  self.regions[id] = region
  return region
end

function World:region(id)
  return self.regions[id]
end

function World:create_entity(region_id, x, y)
  if not self.regions[region_id] then
    return nil, string.format("world: region %s not found", tostring(region_id))
  end
  local id = self.next_entity_id:generate()
  local entity = { id = id, region = region_id, x = x, y = y }
  self.entities[id] = entity
  table.insert(self.regions[region_id].entities, id)
  self:events():emit({ kind = M.EntityCreated, id = id, region = region_id, x = x, y = y })
  return id
end

function World:entity(id)
  return self.entities[id]
end

function World:exists(id)
  return self.entities[id] ~= nil
end

function World:entities_in(region_id)
  local region = self.regions[region_id]
  if not region then
    return nil, false
  end
  return region.entities, true
end

local function contains(list, id)
  for _, v in ipairs(list) do
    if v == id then
      return true
    end
  end
  return false
end

local function remove_id(list, id)
  local out = {}
  for _, v in ipairs(list) do
    if v ~= id then
      out[#out + 1] = v
    end
  end
  return out
end

function World:move_entity(id, region_id)
  local entity = self.entities[id]
  if not entity then
    return string.format("world: entity %s not found", tostring(id))
  end
  if not self.regions[region_id] then
    return string.format("world: region %s not found", tostring(region_id))
  end
  if entity.region == region_id then
    return nil
  end
  local src = self.regions[entity.region]
  if not src or not contains(src.connections, region_id) then
    return string.format("world: region %s not connected to region %s", tostring(entity.region), tostring(region_id))
  end
  src.entities = remove_id(src.entities, id)
  table.insert(self.regions[region_id].entities, id)
  local from = entity.region
  entity.region = region_id
  self:events():emit({ kind = M.RegionTransitioned, entity = id, from = from, to = region_id })
  return nil
end

function World:remove_entity(id)
  local entity = self.entities[id]
  if not entity then
    return string.format("world: entity %s not found", tostring(id))
  end
  local region = self.regions[entity.region]
  if region then
    region.entities = remove_id(region.entities, id)
  end
  self.entities[id] = nil
  self:events():emit({ kind = M.EntityDestroyed, id = id, region = entity.region })
  return nil
end

function World:set_entity_position(id, x, y)
  local entity = self.entities[id]
  if not entity then
    return string.format("world: entity %s not found", tostring(id))
  end
  entity.x = x
  entity.y = y
  return nil
end

function World:connect_regions(a, b)
  local ra = self.regions[a]
  if not ra then
    return string.format("world: region %s not found", tostring(a))
  end
  local rb = self.regions[b]
  if not rb then
    return string.format("world: region %s not found", tostring(b))
  end
  if a == b then
    return string.format("world: cannot connect region %s to itself", tostring(a))
  end
  if not contains(ra.connections, b) then
    table.insert(ra.connections, b)
  end
  if not contains(rb.connections, a) then
    table.insert(rb.connections, a)
  end
  return nil
end

function World:create_obstacle(region_id, x, y, w, h)
  if not self.regions[region_id] then
    return nil, string.format("world: region %s not found", tostring(region_id))
  end
  if w <= 0 or h <= 0 then
    return nil, "world: obstacle width and height must be positive"
  end
  local id = self.next_obstacle_id:generate()
  local obstacle = { id = id, region = region_id, x = x, y = y, w = w, h = h }
  self.obstacles[id] = obstacle
  return obstacle
end

function World:obstacle(id)
  return self.obstacles[id]
end

function World:can_occupy(region_id, cx, cy, w, h)
  if self.solid_at then
    local hw, hh = w / 2, h / 2
    if self.solid_at(region_id, cx, cy)
      or self.solid_at(region_id, cx - hw, cy - hh)
      or self.solid_at(region_id, cx + hw, cy - hh)
      or self.solid_at(region_id, cx - hw, cy + hh)
      or self.solid_at(region_id, cx + hw, cy + hh) then
      return false
    end
  end
  local probe = collision.aabb(cx - w / 2, cy - h / 2, w, h)
  for _, o in pairs(self.obstacles) do
    if o.region == region_id and collision.overlaps(probe, collision.aabb(o.x, o.y, o.w, o.h)) then
      return false
    end
  end
  return true
end

function World:create_interactable(region_id, name, x, y, radius)
  if not self.regions[region_id] then
    return nil, string.format("world: region %s not found", tostring(region_id))
  end
  if radius <= 0 then
    return nil, "world: interactable radius must be positive"
  end
  local id = self.next_interactable_id:generate()
  local it = { id = id, region = region_id, name = name, x = x, y = y, radius = radius }
  self.interactables[id] = it
  return it
end

function World:interactable(id)
  return self.interactables[id]
end

function World:nearest_interactable(region_id, x, y)
  local best, best_dist = nil, 0
  for _, it in pairs(self.interactables) do
    if it.region == region_id then
      local dx, dy = it.x - x, it.y - y
      local d2 = dx * dx + dy * dy
      if d2 <= it.radius * it.radius then
        if best == nil or d2 < (best.x - x) * (best.x - x) + (best.y - y) * (best.y - y) then
          best_dist = math.sqrt(d2)
          best = it
        end
      end
    end
  end
  return best, best_dist, best ~= nil
end

function World:interact(from, target)
  local f = self.entities[from]
  if not f then
    return string.format("world: entity %s not found", tostring(from))
  end
  local it = self.interactables[target]
  if not it then
    return string.format("world: interactable %s not found", tostring(target))
  end
  if f.region ~= it.region then
    return string.format("world: entity in region %s, interactable in region %s", tostring(f.region), tostring(it.region))
  end
  local dx, dy = f.x - it.x, f.y - it.y
  if dx * dx + dy * dy > it.radius * it.radius then
    return string.format("world: interactable %s out of range", tostring(target))
  end
  self:events():emit({ kind = M.Interacted, entity = from, interactable = target, region = it.region, x = it.x, y = it.y })
  return nil
end

function World:add_system(system)
  if self.systems == nil then
    self.systems = {}
  end
  self.systems[#self.systems + 1] = system
end

function World:update(dt)
  if self.systems then
    for _, system in ipairs(self.systems) do
      local err = system:update(self, dt)
      if err then
        return err
      end
    end
  end
  return nil
end

local function id_map(map)
  local out = json.obj({})
  for id, value in pairs(map) do
    out[tostring(id)] = value
  end
  return out
end

function World:__serialize()
  return {
    regions = id_map(self.regions),
    entities = id_map(self.entities),
    obstacles = id_map(self.obstacles),
    interactables = id_map(self.interactables),
    next_region_id = self.next_region_id,
    next_entity_id = self.next_entity_id,
    next_obstacle_id = self.next_obstacle_id,
    next_interactable_id = self.next_interactable_id,
  }
end

local function restore_generator(state, fallback)
  local gen = eid.new_generator()
  if state and state.NextID then
    gen.NextID = state.NextID
  end
  return gen or fallback
end

function World:__deserialize(state)
  self.regions = {}
  for key, value in pairs(state.regions or {}) do
    value.id = tonumber(value.id) or tonumber(key)
    value.entities = value.entities or {}
    value.connections = value.connections or {}
    self.regions[value.id] = value
  end
  self.entities = {}
  for key, value in pairs(state.entities or {}) do
    value.id = tonumber(value.id) or tonumber(key)
    value.region = tonumber(value.region)
    self.entities[value.id] = value
  end
  self.obstacles = {}
  for key, value in pairs(state.obstacles or {}) do
    value.id = tonumber(value.id) or tonumber(key)
    value.region = tonumber(value.region)
    self.obstacles[value.id] = value
  end
  self.interactables = {}
  for key, value in pairs(state.interactables or {}) do
    value.id = tonumber(value.id) or tonumber(key)
    value.region = tonumber(value.region)
    self.interactables[value.id] = value
  end
  self.next_region_id = restore_generator(state.next_region_id)
  self.next_entity_id = restore_generator(state.next_entity_id)
  self.next_obstacle_id = restore_generator(state.next_obstacle_id)
  self.next_interactable_id = restore_generator(state.next_interactable_id)
  self.bus = nil
  self.systems = nil
end

return M