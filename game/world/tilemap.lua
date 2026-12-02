local M = {}

M.TILE = 16
M.WIDTH = 56
M.HEIGHT = 40

M.GRASS = 0
M.GRASS2 = 1
M.FLOWERS = 2
M.DIRT = 3
M.PATH = 4
M.SAND = 5
M.WATER = 6
M.DEEP = 7
M.ROCK = 8
M.CLIFF_TOP = 9
M.CLIFF_FACE = 10
M.STONE = 11
M.BRIDGE = 12
M.JADE = 13

M.SOLID = {
  [M.WATER] = true,
  [M.DEEP] = true,
  [M.ROCK] = true,
  [M.CLIFF_TOP] = true,
  [M.CLIFF_FACE] = true,
}

local function str_hash(s)
  local h = 2166136261
  for i = 1, #s do
    h = (h * 16777619 + s:byte(i)) % 4294967296
  end
  return h
end

local function lcg(seed)
  local s = seed % 2147483647
  if s <= 0 then
    s = s + 2147483646
  end
  return function()
    s = (s * 16807) % 2147483647
    return (s - 1) / 2147483646
  end
end

local Map = {}
Map.__index = Map

function M.new_map(kind, seed, w, h)
  local rand = lcg(str_hash(seed or kind) + 1)
  local self = setmetatable({
    kind = kind,
    seed = seed or kind,
    w = w or M.WIDTH,
    h = h or M.HEIGHT,
    tiles = {},
    decor = {},
    colliders = {},
    exits = {},
    interactables = {},
    npcs = {},
    creatures = {},
    ambient = {},
    spawn = nil,
  }, Map)
  for y = 1, self.h do
    self.tiles[y] = {}
    for x = 1, self.w do
      self.tiles[y][x] = M.GRASS
    end
  end
  self._rand = rand
  return self
end

function Map:in_bounds(x, y)
  return x >= 1 and y >= 1 and x <= self.w and y <= self.h
end

function Map:get(x, y)
  if not self:in_bounds(x, y) then
    return M.ROCK
  end
  return self.tiles[y][x]
end

function Map:set(x, y, tile)
  if self:in_bounds(x, y) then
    self.tiles[y][x] = tile
  end
end

function Map:fill_rect(x0, y0, x1, y1, tile)
  if x1 < x0 then
    x0, x1 = x1, x0
  end
  if y1 < y0 then
    y0, y1 = y1, y0
  end
  for y = y0, y1 do
    for x = x0, x1 do
      self:set(x, y, tile)
    end
  end
end

function Map:scatter(tile, count, x0, y0, x1, y1, predicate)
  if x1 < x0 then
    x0, x1 = x1, x0
  end
  if y1 < y0 then
    y0, y1 = y1, y0
  end
  for _ = 1, count do
    local x = x0 + math.floor(self._rand() * (x1 - x0 + 1))
    local y = y0 + math.floor(self._rand() * (y1 - y0 + 1))
    if predicate == nil or predicate(self:get(x, y)) then
      self:set(x, y, tile)
    end
  end
end

function Map:tile_solid(x, y)
  return M.SOLID[self:get(x, y)] == true
end

function Map:solid_px(px, py)
  local tx = math.floor(px / M.TILE) + 1
  local ty = math.floor(py / M.TILE) + 1
  return self:tile_solid(tx, ty)
end

function Map:pixel_width()
  return self.w * M.TILE
end

function Map:pixel_height()
  return self.h * M.TILE
end

function Map:tile_center(tx)
  return (tx - 1) * M.TILE + M.TILE / 2
end

function Map:add_decor(name, tx, ty, w, h, solid, ox, oy, cw, ch)
  if not self:in_bounds(tx, ty) then
    return nil
  end
  local d = {
    name = name,
    tx = tx, ty = ty,
    x = (tx - 1) * M.TILE + (ox or 0),
    y = ty * M.TILE - h + (oy or 0),
    w = w, h = h, solid = solid == true,
  }
  if cw then
    d.cw = cw
  end
  if ch then
    d.ch = ch
  end
  self.decor[#self.decor + 1] = d
  return d
end

function Map:build_colliders()
  self.colliders = {}
  for _, d in ipairs(self.decor) do
    if d.solid then
      local cw = d.cw or d.w
      local ch = d.ch or math.min(d.h, M.TILE)
      if cw > 0 and ch > 0 then
        self.colliders[#self.colliders + 1] = {
          x = d.x + (d.w - cw) / 2,
          y = d.y + d.h - ch,
          w = cw,
          h = ch,
        }
      end
    end
  end
  return self.colliders
end

function Map:add_obstacles(world, region_id)
  if self.colliders == nil or #self.colliders == 0 then
    self:build_colliders()
  end
  for _, c in ipairs(self.colliders) do
    world:create_obstacle(region_id, c.x, c.y, c.w, c.h)
  end
  return #self.colliders
end

function Map:border(tile, thickness)
  thickness = thickness or 2
  self:fill_rect(1, 1, self.w, thickness, tile)
  self:fill_rect(1, self.h - thickness + 1, self.w, self.h, tile)
  self:fill_rect(1, 1, thickness, self.h, tile)
  self:fill_rect(self.w - thickness + 1, 1, self.w, self.h, tile)
end

return M