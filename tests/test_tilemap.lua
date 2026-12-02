local H = require("tests.harness")
local tilemap = require("game.world.tilemap")
local tileset = require("game.world.tileset")
local builder = require("game.world.builder")
local world = require("game.world.world")

local function count_solid(map)
  local n = 0
  for y = 1, map.h do
    for x = 1, map.w do
      if map:tile_solid(x, y) then
        n = n + 1
      end
    end
  end
  return n
end

H.test("tilemap default size matches the runtime tile size", function()
  local m = tilemap.new_map("test", "seed")
  H.eq(m.w, tilemap.WIDTH)
  H.eq(m.h, tilemap.HEIGHT)
  H.eq(m:tile_center(1), tilemap.TILE / 2)
  H.eq(m:tile_center(2), tilemap.TILE * 1.5)
  H.eq(m:pixel_width(), tilemap.WIDTH * tilemap.TILE)
end)

H.test("tilemap explicit dimensions are honoured", function()
  local m = tilemap.new_map("interior", "seed", 44, 24)
  H.eq(m.w, 44)
  H.eq(m.h, 24)
  H.eq(m:get(44, 24), tilemap.GRASS)
  H.eq(m:get(45, 24), tilemap.ROCK, "out of bounds reads as solid")
end)

H.test("tilemap fill_rect normalizes reversed corners", function()
  local m = tilemap.new_map("test", "seed", 8, 8)
  m:fill_rect(5, 5, 2, 2, tilemap.ROCK)
  H.eq(m:get(2, 2), tilemap.ROCK)
  H.eq(m:get(5, 5), tilemap.ROCK)
  H.eq(m:get(1, 1), tilemap.GRASS)
end)

H.test("tilemap scatter only writes allowed tiles", function()
  local m = tilemap.new_map("test", "seed", 10, 10)
  m:fill_rect(1, 1, 5, 10, tilemap.GRASS)
  m:fill_rect(6, 1, 10, 10, tilemap.WATER)
  m:scatter(tilemap.FLOWERS, 200, 1, 1, 10, 10, function(t) return t == tilemap.GRASS end)
  for y = 1, 10 do
    for x = 1, 10 do
      local t = m:get(x, y)
      if x <= 5 then
        H.truthy(t == tilemap.GRASS or t == tilemap.FLOWERS)
      else
        H.eq(t, tilemap.WATER)
      end
    end
  end
end)

H.test("tilemap solid_px resolves tiles", function()
  local m = tilemap.new_map("test", "solid")
  m:fill_rect(1, 1, m.w, m.h, tilemap.GRASS)
  m:border(tilemap.ROCK, 1)
  H.truthy(m:solid_px(2, 2), "border should be solid")
  H.falsy(m:solid_px(m:tile_center(5), m:tile_center(5)))
  H.truthy(count_solid(m) > 0)
end)

H.test("tilemap decor builds colliders and obstacles", function()
  local w = world.new()
  local r = w:create_region("Test")
  local m = tilemap.new_map("test", "decor")
  m:add_decor("house", 4, 4, 64, 64, true, nil, nil, 56, 58)
  m:add_decor("bush", 8, 8, 20, 16, false)
  H.eq(#m.decor, 2)
  m:build_colliders()
  H.eq(#m.colliders, 1, "only solid decor becomes a collider")
  local before = 0
  for _ in pairs(w.obstacles) do before = before + 1 end
  local added = m:add_obstacles(w, r.id)
  local after = 0
  for _ in pairs(w.obstacles) do after = after + 1 end
  H.eq(added, 1)
  H.eq(after - before, added)
  local o = m.colliders[1]
  H.eq(o.x, (4 - 1) * tilemap.TILE + 4)
  H.eq(o.y, 4 * tilemap.TILE - 58)
  H.eq(o.w, 56)
  H.eq(o.h, 58)
end)

H.test("tileset maps names to terrain sheet indices", function()
  H.eq(tileset.id("grass"), tilemap.GRASS)
  H.eq(tileset.id("JADE"), tilemap.JADE)
  H.eq(tileset.name_for(tilemap.CLIFF_FACE), "cliff_face")
  H.eq(tileset.count, 14)
  H.truthy(tileset.is_solid(tilemap.ROCK))
  H.falsy(tileset.is_solid(tilemap.BRIDGE))
  H.truthy(tileset.is_water(tilemap.DEEP))
  H.falsy(tileset.is_valid(99))
  H.eq(select(2, tileset.id("lava")), "tileset: unknown tile \"lava\"")
end)

H.test("builder road bridges water and props never cover paths", function()
  local spec = {
    name = "Probe",
    kind = "test",
    width = 20,
    height = 12,
    paint = {
      { "fill", "grass" },
      { "ellipse", "water", 6, 6, 3, 2 },
      { "road", { { 2, 6 }, { 18, 6 } }, 2 },
      { "border", "rock", 1 },
    },
    props = {
      { "trail", "rock", 2, 2, 17, 10, 40 },
    },
    spawn = { tx = 2, ty = 6 },
    exits = {},
  }
  local map = builder.build(spec)
  H.eq(map.name, "Probe")
  H.eq(map.w, 20)
  H.eq(tileset.name_for(map:get(6, 6)), "bridge", "road must bridge the river centre")
  H.eq(tileset.name_for(map:get(2, 6)), "path")
  H.eq(tileset.name_for(map:get(18, 6)), "path")
  for _, d in ipairs(map.decor) do
    H.falsy(d.solid and tileset.is_solid(map:get(d.tx, d.ty)),
      "solid prop at " .. d.tx .. "," .. d.ty .. " must not sit on a path")
  end
end)

H.test("builder side detection and entry offsets", function()
  H.eq(builder.side_for(29, 2, 56, 40), "top")
  H.eq(builder.side_for(29, 39, 56, 40), "bottom")
  H.eq(builder.side_for(2, 36, 56, 40), "left")
  H.eq(builder.side_for(55, 20, 56, 40), "right")
  H.eq(builder.side_for(10, 10, 56, 40), "none")
  local dx, dy = builder.entry_offset("top")
  H.eq(dx, 0)
  H.eq(dy, 20)
  dx, dy = builder.entry_offset("bottom")
  H.eq(dy, -20)
  dx, dy = builder.entry_offset("left")
  H.eq(dx, 20)
  dx, dy = builder.entry_offset("right")
  H.eq(dx, -20)
end)