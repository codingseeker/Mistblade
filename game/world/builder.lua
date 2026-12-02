local tilemap = require("game.world.tilemap")
local tileset = require("game.world.tileset")

local M = {}

M.TILE = tilemap.TILE
M.SCENERY = tileset.set({ "grass", "grass2", "flowers", "dirt", "path", "sand", "jade", "stone", "bridge" })
M.NATURAL = tileset.set({ "grass", "grass2", "flowers", "dirt", "sand", "jade" })

M.PROP = {
  tree = { w = 32, h = 48, cw = 12, ch = 10, solid = true },
  tree2 = { w = 32, h = 48, cw = 12, ch = 10, solid = true },
  pine = { w = 32, h = 48, cw = 12, ch = 10, solid = true },
  bush = { w = 20, h = 16, solid = false },
  rock = { w = 20, h = 15, cw = 18, ch = 11, solid = true },
  jade_crystal = { w = 16, h = 26, cw = 12, ch = 12, solid = true },
  lantern = { w = 12, h = 26, cw = 8, ch = 6, solid = true },
  sign = { w = 16, h = 22, cw = 10, ch = 6, solid = false },
  shrine = { w = 40, h = 44, cw = 32, ch = 14, solid = true },
  house = { w = 64, h = 64, cw = 56, ch = 58, solid = true },
  well = { w = 26, h = 22, cw = 20, ch = 12, solid = true },
  dummy = { w = 16, h = 26, cw = 10, ch = 10, solid = true },
  herb = { w = 14, h = 14, solid = false },
  statue = { w = 24, h = 42, cw = 16, ch = 12, solid = true },
  gate = { w = 48, h = 42, solid = false },
}

local function tile(name)
  local id, err = tileset.id(name)
  if id == nil then
    error(err)
  end
  return id
end

local function segments(points)
  local out = {}
  for i = 1, #points - 1 do
    local ax, ay = points[i][1], points[i][2]
    local bx, by = points[i + 1][1], points[i + 1][2]
    local dx, dy = bx - ax, by - ay
    local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy)) * 2))
    for s = 0, steps do
      local t = s / steps
      out[#out + 1] = { ax + dx * t, ay + dy * t }
    end
  end
  return out
end

local function stamp_box(map, width, write)
  local lo = -math.floor((width - 1) / 2)
  for dy = lo, lo + width - 1 do
    for dx = lo, lo + width - 1 do
      write(dx, dy)
    end
  end
end

local OP = {}

function OP.fill(map, a)
  map:fill_rect(1, 1, map.w, map.h, a[1])
end

function OP.rect(map, a)
  map:fill_rect(a[2], a[3], a[4], a[5], a[1])
end

function OP.frame(map, a)
  map:fill_rect(a[2], a[3], a[4], a[3], a[1])
  map:fill_rect(a[2], a[5], a[4], a[5], a[1])
  map:fill_rect(a[2], a[3], a[2], a[5], a[1])
  map:fill_rect(a[4], a[3], a[4], a[5], a[1])
end

function OP.disc(map, a)
  local t, cx, cy, r = a[1], a[2], a[3], a[4]
  for y = cy - r, cy + r do
    for x = cx - r, cx + r do
      local dx, dy = x - cx, y - cy
      if dx * dx + dy * dy <= r * r + r then
        map:set(x, y, t)
      end
    end
  end
end

function OP.ellipse(map, a)
  local t, cx, cy, rx, ry = a[1], a[2], a[3], a[4], a[5]
  for y = cy - ry, cy + ry do
    for x = cx - rx, cx + rx do
      local dx = (x - cx) / (rx + 0.5)
      local dy = (y - cy) / (ry + 0.5)
      if dx * dx + dy * dy <= 1.0 then
        map:set(x, y, t)
      end
    end
  end
end

function OP.line(map, a)
  local t, width = a[1], a[3] or 1
  for _, point in ipairs(segments(a[2])) do
    stamp_box(map, width, function(dx, dy)
      map:set(math.floor(point[1]) + dx, math.floor(point[2]) + dy, t)
    end)
  end
end

function OP.road(map, a)
  local path, bridge = tile("path"), tile("bridge")
  local width = a[2] or 2
  for _, point in ipairs(segments(a[1])) do
    stamp_box(map, width, function(dx, dy)
      local x, y = math.floor(point[1]) + dx, math.floor(point[2]) + dy
      local current = map:get(x, y)
      if current == bridge or tileset.is_water(current) then
        map:set(x, y, bridge)
      else
        map:set(x, y, path)
      end
    end)
  end
end

function OP.bridge(map, a)
  local width = a[2] or 1
  for _, point in ipairs(segments(a[1])) do
    stamp_box(map, width, function(dx, dy)
      map:set(math.floor(point[1]) + dx, math.floor(point[2]) + dy, tile("bridge"))
    end)
  end
end

function OP.fence(map, a)
  map:fill_rect(a[2], a[3], a[4], a[5], a[1])
  for _, g in ipairs(a[6] or {}) do
    map:fill_rect(g[1], g[2], g[3], g[4], tile("path"))
  end
end

function OP.scatter(map, a)
  local allow = a[7] and tileset.set(a[7]) or M.SCENERY
  map:scatter(a[1], a[2], a[3], a[4], a[5], a[6], function(current)
    local name = tileset.name_for(current)
    return name ~= nil and allow[name] == true
  end)
end

function OP.shore(map, a)
  local target = tileset.set(a[3] or { "water", "deep" })
  local depth = a[2] or 1
  local seen = {}
  local queue = {}
  for y = 1, map.h do
    for x = 1, map.w do
      local name = tileset.name_for(map:get(x, y))
      if name and target[name] then
        local key = y * (map.w + 2) + x
        seen[key] = true
        queue[#queue + 1] = { x = x, y = y, d = 0 }
      end
    end
  end
  local head = 1
  while head <= #queue do
    local cell = queue[head]
    head = head + 1
    local name = tileset.name_for(map:get(cell.x, cell.y))
    if name and not target[name] then
      map:set(cell.x, cell.y, a[1])
    end
    if cell.d < depth then
      local n = {
        { cell.x + 1, cell.y }, { cell.x - 1, cell.y },
        { cell.x, cell.y + 1 }, { cell.x, cell.y - 1 },
      }
      for _, p in ipairs(n) do
        local key = p[2] * (map.w + 2) + p[1]
        if map:in_bounds(p[1], p[2]) and not seen[key] then
          seen[key] = true
          queue[#queue + 1] = { x = p[1], y = p[2], d = cell.d + 1 }
        end
      end
    end
  end
end

function OP.rim(map, a)
  local body, face, top = a[1], a[2] or tile("cliff_face"), a[3] or tile("cliff_top")
  local grid = {}
  for y = 1, map.h do
    grid[y] = {}
    for x = 1, map.w do
      grid[y][x] = map:get(x, y)
    end
  end
  local function open_at(x, y)
    if not map:in_bounds(x, y) then
      return false
    end
    local id = grid[y][x]
    return id ~= body and not tileset.is_solid(id)
  end
  for y = 1, map.h do
    for x = 1, map.w do
      if grid[y][x] == body then
        if open_at(x + 1, y) or open_at(x - 1, y) or open_at(x, y + 1) or open_at(x, y - 1) then
          map:set(x, y, face)
        end
      end
    end
  end
  for y = 1, map.h do
    for x = 1, map.w do
      if map:get(x, y) == body then
        if map:get(x + 1, y) == face or map:get(x - 1, y) == face
          or map:get(x, y + 1) == face or map:get(x, y - 1) == face then
          map:set(x, y, top)
        end
      end
    end
  end
end

function OP.border(map, a)
  map:border(a[1], a[2] or 2)
end

function OP.rubble(map, a)
  local allow = a[7] and tileset.set(a[7]) or { stone = true, dirt = true }
  map:scatter(a[1], a[2], a[3], a[4], a[5], a[6], function(current)
    local name = tileset.name_for(current)
    return name ~= nil and allow[name] == true
  end)
end

local function prop_def(name)
  local def = M.PROP[name]
  if not def then
    error("builder: unknown prop " .. tostring(name))
  end
  return def
end

function M.reserve(ctx, tx, ty)
  local row = ctx.occupied[ty]
  if row then
    row[tx] = true
  end
end

function M.reserve_roads(ctx)
  local map = ctx.map
  local path = tileset.id("path")
  local bridge = tileset.id("bridge")
  for y = 1, map.h do
    for x = 1, map.w do
      local id = map:get(x, y)
      if id == path or id == bridge then
        M.reserve(ctx, x, y)
      end
    end
  end
end

function M.reserve_spec(ctx, spec)
  local function tile_of(list)
    for _, item in ipairs(list or {}) do
      M.reserve(ctx, item.tx, item.ty)
    end
  end
  tile_of(spec.exits)
  tile_of(spec.interactables)
  tile_of(spec.npcs)
  tile_of(spec.creatures)
  if spec.spawn then
    M.reserve(ctx, spec.spawn.tx, spec.spawn.ty)
  end
  for _, e in ipairs(spec.exits or {}) do
    local dx, dy = 0, 0
    if e.side == "top" then dy = 1 elseif e.side == "bottom" then dy = -1
    elseif e.side == "left" then dx = 1 elseif e.side == "right" then dx = -1 end
    if dx ~= 0 or dy ~= 0 then
      M.reserve(ctx, e.tx + dx, e.ty + dy)
    end
  end
end

local function add_prop(ctx, name, tx, ty, solid_override)
  local def = prop_def(name)
  local map = ctx.map
  if not map:in_bounds(tx, ty) then
    return nil
  end
  local span = math.max(1, math.ceil(def.w / tilemap.TILE))
  if not ctx.force then
    for dx = 0, span - 1 do
      if ctx.occupied[ty][tx + dx] then
        return nil
      end
    end
  end
  for dx = 0, span - 1 do
    ctx.occupied[ty][tx + dx] = true
  end
  return map:add_decor(name, tx, ty, def.w, def.h,
    solid_override == nil and def.solid or solid_override, nil, nil, def.cw, def.ch)
end

function OP.prop(map, a, ctx)
  return add_prop(ctx, a[1], a[2], a[3], a[4])
end

function OP.row(map, a, ctx)
  local name, x0, y0, x1, y1, step, solid = a[1], a[2], a[3], a[4], a[5], a[6] or 1, a[7]
  local dx, dy = x1 - x0, y1 - y0
  local span = math.max(math.abs(dx), math.abs(dy))
  for i = 0, span, step do
    local t = span == 0 and 0 or i / span
    add_prop(ctx, name, math.floor(x0 + dx * t + 0.5), math.floor(y0 + dy * t + 0.5), solid)
  end
end

function OP.grove(map, a, ctx)
  local name, x0, y0, x1, y1, count = a[1], a[2], a[3], a[4], a[5], a[6]
  local allow = a[7] and tileset.set(a[7]) or M.NATURAL
  local placed = 0
  for _ = 1, count * 12 do
    if placed >= count then
      break
    end
    local x = x0 + math.floor(map._rand() * (x1 - x0 + 1))
    local y = y0 + math.floor(map._rand() * (y1 - y0 + 1))
    local current = tileset.name_for(map:get(x, y))
    if current and allow[current] then
      if add_prop(ctx, name, x, y) then
        placed = placed + 1
      end
    end
  end
end

function OP.trail(map, a, ctx)
  local name, x0, y0, x1, y1, count = a[1], a[2], a[3], a[4], a[5], a[6]
  local placed = 0
  for _ = 1, count * 14 do
    if placed >= count then
      break
    end
    local x = x0 + math.floor(map._rand() * (x1 - x0 + 1))
    local y = y0 + math.floor(map._rand() * (y1 - y0 + 1))
    local current = tileset.name_for(map:get(x, y))
    if current and (M.SCENERY[current] or current == "path") then
      if add_prop(ctx, name, x, y) then
        placed = placed + 1
      end
    end
  end
end

M.OPS = OP

local TILE_ARGS = {
  fill = { 1 },
  rect = { 1 },
  frame = { 1 },
  disc = { 1 },
  ellipse = { 1 },
  line = { 1 },
  fence = { 1 },
  scatter = { 1 },
  shore = { 1 },
  rim = { 1, 2, 3 },
  border = { 1 },
  rubble = { 1 },
}

local PROP_OPS = { prop = true, row = true, grove = true, trail = true }

local function apply(map, ctx, ops)
  for _, op in ipairs(ops or {}) do
    local fn = OP[op[1]]
    if not fn then
      error("builder: unknown op " .. tostring(op[1]))
    end
    local slots = TILE_ARGS[op[1]]
    local args = {}
    for i = 2, #op do
      args[i - 1] = op[i]
    end
    if slots then
      for _, slot in ipairs(slots) do
        if args[slot] ~= nil then
          args[slot] = tile(args[slot])
        end
      end
    end
    if PROP_OPS[op[1]] then
      fn(map, args, ctx)
    else
      fn(map, args)
    end
  end
end

function M.build(spec)
  if type(spec) ~= "table" then
    error("builder: spec must be a table")
  end
  local map = tilemap.new_map(spec.kind or spec.name, spec.seed or spec.name,
    spec.width, spec.height)
  map.name = spec.name
  map.sky = spec.sky
  map.ambient = spec.ambient or { "mote", "leaf" }
  local ctx = { map = map, occupied = {}, force = false }
  for y = 0, map.h + 1 do
    ctx.occupied[y] = {}
  end

  apply(map, ctx, spec.paint)
  M.reserve_roads(ctx)
  M.reserve_spec(ctx, spec)
  apply(map, ctx, spec.props)

  map.spawn = spec.spawn
  map.exits = {}
  for _, e in ipairs(spec.exits or {}) do
    map.exits[#map.exits + 1] = {
      name = e.name,
      tx = e.tx,
      ty = e.ty,
      target = e.target,
      side = e.side or M.side_for(e.tx, e.ty, map.w, map.h),
    }
  end
  map.interactables = {}
  for _, it in ipairs(spec.interactables or {}) do
    map.interactables[#map.interactables + 1] = {
      name = it.name,
      kind = it.kind or "lore",
      tx = it.tx,
      ty = it.ty,
      radius = it.radius or 26,
      x = map:tile_center(it.tx),
      y = map:tile_center(it.ty),
    }
  end
  map.npcs = {}
  for _, npc in ipairs(spec.npcs or {}) do
    map.npcs[#map.npcs + 1] = {
      name = npc.name,
      role = npc.role or "villager",
      tx = npc.tx,
      ty = npc.ty,
      facing = npc.facing or "down",
      lines = npc.lines,
    }
  end
  map.creatures = {}
  for _, cr in ipairs(spec.creatures or {}) do
    map.creatures[#map.creatures + 1] = { role = cr.role or "beast", tx = cr.tx, ty = cr.ty }
  end
  map:build_colliders()
  return map
end

function M.side_for(tx, ty, w, h)
  local top, bottom = ty <= 2, ty >= h - 1
  local left, right = tx <= 2, tx >= w - 1
  if (top or bottom) and not (left or right) then
    return top and "top" or "bottom"
  end
  if (left or right) and not (top or bottom) then
    return left and "left" or "right"
  end
  return "none"
end

function M.entry_offset(side)
  if side == "top" then
    return 0, 20
  end
  if side == "bottom" then
    return 0, -20
  end
  if side == "left" then
    return 20, 0
  end
  if side == "right" then
    return -20, 0
  end
  return 0, 0
end

return M