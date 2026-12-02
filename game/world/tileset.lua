local tilemap = require("game.world.tilemap")

local M = {}

M.TILE = tilemap.TILE
M.SOLID_NAMES = { water = true, deep = true, rock = true, cliff_top = true, cliff_face = true }
M.WATER_NAMES = { water = true, deep = true }

local ORDER = {
  "grass", "grass2", "flowers", "dirt", "path", "sand", "water",
  "deep", "rock", "cliff_top", "cliff_face", "stone", "bridge", "jade",
}

M.names = ORDER
M.count = #ORDER
M.by_name = {}
M.name_of = {}

for i = 1, #ORDER do
  local name = ORDER[i]
  local key = string.upper(name)
  M.by_name[name] = tilemap[key]
  M.name_of[tilemap[key]] = name
end

function M.id(name)
  local value = M.by_name[tostring(name):lower()]
  if value == nil then
    return nil, string.format("tileset: unknown tile %q", tostring(name))
  end
  return value
end

function M.name_for(id)
  return M.name_of[id]
end

function M.is_valid(id)
  return M.name_of[id] ~= nil
end

function M.is_solid(id)
  local name = M.name_of[id]
  return name ~= nil and M.SOLID_NAMES[name] == true
end

function M.is_water(id)
  local name = M.name_of[id]
  return name ~= nil and M.WATER_NAMES[name] == true
end

function M.set(list)
  local out = {}
  for _, value in ipairs(list or {}) do
    out[value] = true
  end
  return out
end

return M