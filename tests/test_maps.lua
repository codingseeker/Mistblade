local H = require("tests.harness")
local atlas = require("game.world.atlas")
local builder = require("game.world.builder")
local nav = require("game.world.nav")
local tileset = require("game.world.tileset")
local world = require("game.world.world")
local json = require("engine.json")
local log = require("engine.log")
local config = require("engine.config")
local run = require("engine.run.engine")
local play = require("game.play")

local function root_of()
  local info = debug.getinfo(1, "S")
  local dir = info.source:sub(2):gsub("[^/\\]+$", "")
  return dir .. "/../"
end

H.test("atlas exposes every registered region", function()
  for _, key in ipairs(atlas.order) do
    local spec = atlas.spec(key)
    H.truthy(spec, key .. " must have a spec module")
    H.eq(spec.name, atlas.name(key))
    H.eq(atlas.key_for_name(spec.name), key)
    H.truthy(atlas.SPEC_FILES[key] ~= nil)
  end
  H.eq(atlas.start, "qinghe")
  H.eq(atlas.name(atlas.start), "Qinghe Valley")
end)

H.test("atlas maps build from their specs", function()
  for _, key in ipairs(atlas.order) do
    local map, err = atlas.map(key)
    H.truthy(map, key .. " failed to build: " .. tostring(err))
    H.eq(map.name, atlas.name(key))
    H.truthy(map.w > 0 and map.h > 0, key .. " needs dimensions")
    H.eq(map.spawn ~= nil, true, key .. " needs a spawn point")
    H.truthy(map.sky ~= nil, key .. " needs a sky colour")
    H.eq(#map.colliders > 0, true, key .. " needs collision from decor")
  end
end)

H.test("atlas maps build deterministically", function()
  for _, key in ipairs({ "qinghe", "mistwood" }) do
    local a = atlas.map(key)
    atlas.forget(key)
    local b = atlas.map(key)
    for y = 1, a.h do
      for x = 1, a.w do
        H.eq(b:get(x, y), a:get(x, y), key .. " tile drift at " .. x .. "," .. y)
      end
    end
    H.eq(#b.decor, #a.decor, key .. " decor count drift")
  end
end)

H.test("map tiles only reference the generated terrain sheet", function()
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    for y = 1, map.h do
      for x = 1, map.w do
        H.truthy(tileset.is_valid(map:get(x, y)),
          key .. " has an unknown tile at " .. x .. "," .. y)
      end
    end
  end
end)

H.test("map decor references existing props and sprites", function()
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    for _, d in ipairs(map.decor) do
      H.truthy(builder.PROP[d.name] ~= nil, key .. " unknown prop " .. tostring(d.name))
      H.truthy(d.tx >= 1 and d.tx <= map.w and d.ty >= 1 and d.ty <= map.h,
        key .. " decor out of bounds")
    end
  end
end)

H.test("every map passes structural validation", function()
  local report = atlas.validate_all()
  for _, key in ipairs(atlas.order) do
    local problems = report[key]
    H.eq(#problems, 0, key .. ": " .. table.concat(problems, " | "))
  end
end)

H.test("region graph is fully connected", function()
  H.eq(#atlas.graph_reachable(), 0)
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    for _, exit in ipairs(map.exits) do
      local target = atlas.key_for_name(exit.target)
      H.truthy(target, key .. " exit points at unknown region " .. tostring(exit.target))
      H.truthy(atlas.linked(key, target), key .. " exit is not a declared link")
      local back = false
      for _, te in ipairs(atlas.map(target).exits) do
        if te.target == map.name then back = true end
      end
      H.truthy(back, key .. " -> " .. target .. " has no return exit")
    end
  end
end)

H.test("qinghe valley contains the verified landmarks", function()
  local map = atlas.map("qinghe")
  local names = {}
  for _, it in ipairs(map.interactables) do names[it.name] = true end
  local exits = {}
  for _, e in ipairs(map.exits) do exits[e.name] = e.target end
  H.truthy(names["temple altar"], "Jadecrest Temple altar missing")
  H.truthy(names["training dummy"], "Training Grounds missing")
  H.truthy(names["village well"], "Qinghe Town well missing")
  H.truthy(names["spirit spring"], "Clearwater Lake spring missing")
  H.truthy(names["jade vein"], "jade vein missing")
  H.truthy(names["orchid herb patch"] and names["field herb patch"], "herbs missing")
  H.truthy(names["ruined stele"], "Abandoned Ruins missing")
  H.eq(exits["Crane Gate"], "Skyreach Sect")
  H.eq(exits["West Trail"], "Mistwood Wilderness")
  H.eq(exits["Emerald Cave"], "Emerald Cave Depths")
  H.eq(exits["Abandoned Ruins"], "Ruined Ancestral Hall")
  H.truthy(#map.npcs >= 5, "the valley needs townsfolk")
  H.truthy(#map.creatures >= 4, "the valley needs roaming beasts")
end)

H.test("bridges keep both river banks reachable", function()
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    local seen, cols = nav.flood_from_tile(map, map.colliders, map.spawn.tx, map.spawn.ty)
    for _, e in ipairs(map.exits) do
      H.truthy(nav.reaches_tile(seen, cols, map, e.tx, e.ty),
        key .. " exit " .. e.name .. " is cut off from the spawn")
    end
  end
end)

H.test("map colliders stay inside the map bounds", function()
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    local pw, ph = map:pixel_width(), map:pixel_height()
    for _, c in ipairs(map.colliders) do
      H.truthy(c.w > 0 and c.h > 0, key .. " empty collider")
      H.truthy(c.x >= 0 and c.y >= 0, key .. " collider outside the map")
      H.truthy(c.x + c.w <= pw and c.y + c.h <= ph + 8,
        key .. " collider past the map edge")
    end
  end
end)

H.test("map obstacles register on the world layer", function()
  local w = world.new()
  local region = w:create_region("probe")
  local map = atlas.map("qinghe")
  local added = map:add_obstacles(w, region.id)
  H.eq(added, #map.colliders)
  local total = 0
  for _ in pairs(w.obstacles) do total = total + 1 end
  H.eq(total, added)
end)

H.test("required assets exist on disk", function()
  local root = root_of()
  local required = { "terrain.png" }
  local props = { "house", "gate", "statue", "shrine", "well", "lantern", "sign",
    "bush", "rock", "tree", "tree2", "pine", "jade_crystal", "herb", "dummy" }
  for _, name in ipairs(props) do
    required[#required + 1] = "props/" .. name .. ".png"
  end
  required[#required + 1] = "characters/player.png"
  required[#required + 1] = "characters/villager.png"
  required[#required + 1] = "characters/elder.png"
  required[#required + 1] = "characters/cultivator.png"
  required[#required + 1] = "creatures/beast.png"
  required[#required + 1] = "creatures/spirit.png"
  required[#required + 1] = "effects/mote.png"
  required[#required + 1] = "effects/spark.png"
  required[#required + 1] = "effects/qi.png"
  for _, path in ipairs(required) do
    local full = root .. "assets/generated/" .. path
    local f = io.open(full, "rb")
    H.truthy(f ~= nil, "missing asset " .. full)
    if f then f:close() end
  end
end)

H.test("terrain sheet has one frame per tile name", function()
  local root = root_of()
  local f = io.open(root .. "assets/generated/terrain.png", "rb")
  H.truthy(f ~= nil)
  if f then f:close() end
  H.eq(tileset.count, 14)
  H.eq(tileset.id("bridge"), 12)
  H.eq(tileset.name_for(13), "jade")
end)

local function boot()
  local logger = log.new("error")
  local p = play.new({ logger = logger })
  local e, err = run.new(config.default(), { log = logger })
  H.falsy(err)
  H.falsy(e:init(p))
  e.game = p
  return p, e
end

H.test("play populates only the visited region", function()
  local p = boot()
  local start_region = p:region_id()
  H.truthy(p.populated[start_region])
  local obstacles = 0
  for _ in pairs(p:world().obstacles) do obstacles = obstacles + 1 end
  H.truthy(obstacles > 0, "the starting region needs obstacles")
  for id in pairs(p.populated) do
    if id ~= start_region then
      H.truthy(false, "region " .. tostring(id) .. " should not be populated at boot")
    end
  end
end)

H.test("play walkthrough crosses every region link", function()
  local p, e = boot()
  local visited = { [p:region_name()] = true }
  local guard = 0
  while guard < 64 do
    guard = guard + 1
    local map = p:current_map()
    local moved = false
    for _, exit in ipairs(map.exits) do
      local target = p:map_for_name(exit.target)
      H.truthy(target, exit.target .. " must be loadable")
      if not visited[target.name] then
        p:place_player(map.name, map:tile_center(exit.tx), map:tile_center(exit.ty))
        p.exit_cool = 0
        H.falsy(e:run_one_tick())
        H.eq(p:region_name(), target.name)
        H.truthy(p.populated[p:region_id()], "arrival must populate the region")
        local pos = p:player_entity()
        H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
          "player spawned inside collision in " .. target.name)
        visited[target.name] = true
        moved = true
        break
      end
    end
    if not moved then
      local back
      for _, exit in ipairs(map.exits) do
        if visited[exit.target] then back = exit.target end
      end
      if not back then break end
      p:place_player(map.name, map:tile_center(map.exits[1].tx), map:tile_center(map.exits[1].ty))
      p.exit_cool = 0
      H.falsy(e:run_one_tick())
    end
  end
  local total = 0
  for _ in pairs(visited) do total = total + 1 end
  H.eq(total, #atlas.order, "walkthrough must reach every region")
end)

H.test("legacy save data migrates onto the new region graph", function()
  local p = boot()
  p.inventory:add("herb", "Spirit Herb", 5)
  local expected_herbs = p.inventory:count("herb")
  local data = p:save()
  local decoded = json.decode(data)
  H.truthy(decoded ~= nil and type(decoded.game) == "string")
  local legacy_state = json.decode(decoded.game)
  H.truthy(legacy_state ~= nil and legacy_state.state ~= nil)
  local world_state = legacy_state.state.world
  local regions = world_state.regions
  local legacy_start, drop = nil, {}
  local keep = {}
  for key, region_id in pairs(p.region_ids) do
    local legacy = nil
    for legacy_name, legacy_key in pairs(atlas.legacy) do
      if legacy_key == key then legacy = legacy_name end
    end
    local region = regions[tostring(region_id)]
    if region then
      if legacy then
        region.name = legacy
        keep[tostring(region_id)] = true
        if key == atlas.start then legacy_start = region_id end
      else
        drop[tostring(region_id)] = true
      end
    end
  end
  for id in pairs(drop) do regions[id] = nil end
  for id, entity in pairs(world_state.entities) do
    if drop[tostring(entity.region)] then world_state.entities[id] = nil end
  end
  for _, region in pairs(regions) do
    region.connections = {}
    for other in pairs(regions) do
      if other ~= tostring(region.id) then
        region.connections[#region.connections + 1] = tonumber(other)
      end
    end
  end
  local player_id = p.g.player.id
  world_state.entities[tostring(player_id)] = {
    id = player_id, region = legacy_start, x = 700, y = 600,
  }
  for id, region in pairs(regions) do
    region.entities = {}
    if tonumber(id) == legacy_start then
      region.entities = { player_id }
    end
  end
  world_state.obstacles = {}
  world_state.interactables = {}
  decoded.game = json.encode(legacy_state)

  local p2 = boot()
  H.falsy(p2:load(json.encode(decoded)))
  H.eq(p2:region_name(), "Qinghe Valley", "legacy regions must be renamed")
  H.truthy(p2:current_map())
  local pos = p2:player_entity()
  H.truthy(pos, "player entity survives migration")
  H.truthy(p2:world():can_occupy(p2:region_id(), pos.x, pos.y, 1, 1),
    "migrated player must stand on walkable ground")
  H.truthy(p2.populated[p2:region_id()], "migrated region must be populated")
  H.truthy(#p2:npcs() >= 1, "migrated region keeps its npcs")
  H.eq(p2.inventory:count("herb"), expected_herbs, "inventory survives the migration")
  for _, key in ipairs(atlas.order) do
    local region = p2:world():region(p2.region_ids[key])
    H.truthy(region, key .. " region must exist after migration")
    H.eq(region.name, atlas.name(key))
  end
  local target = p2.region_ids.mistwood
  H.falsy(p2:world():move_entity(p2.g.player.id, target), "migrated graph stays connected")
  local wild = p2:map_for_name("Mistwood Wilderness")
  p2:place_player("Mistwood Wilderness", wild:tile_center(wild.spawn.tx), wild:tile_center(wild.spawn.ty))
  H.eq(p2:region_name(), "Mistwood Wilderness")
  local moved = p2:player_entity()
  H.truthy(p2:world():can_occupy(p2:region_id(), moved.x, moved.y, 1, 1))
  H.truthy(#p2:npcs() >= 1, "revisited regions repopulate after a load")
end)

H.test("save round trip keeps the region and map in sync", function()
  local p = boot()
  local map = p:map_for_name("Skyreach Sect")
  p:place_player(map.name, map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty))
  local data = p:save()
  H.truthy(type(data) == "string")
  local p2 = boot()
  H.falsy(p2:load(data))
  H.eq(p2:region_name(), "Skyreach Sect")
  H.truthy(p2:current_map())
  local pos = p2:player_entity()
  H.truthy(p2:world():can_occupy(p2:region_id(), pos.x, pos.y, 1, 1))
  H.truthy(#p2:npcs() >= 1)
end)

H.test("rendering a region draws only what the camera sees", function()
  local p = boot()
  local calls = 0
  local canvas = {
    width = 1280, height = 720,
    fill = function() end,
    fill_rect = function() end,
    stroke_rect = function() end,
    draw_image = function() calls = calls + 1 end,
    print = function() end,
    measure = function(text) return #tostring(text) * 7, 12 end,
  }
  local img = { width = 16, height = 24 }
  local fake = {
    get = function() return img end,
    draw = function(self, c) c:draw_image(0, 0, img, 0, 0, 16, 16, 1, false) end,
    draw_char = function(self, c) c:draw_image(0, 0, img, 0, 0, 16, 24, 1, false) end,
    draw_tile = function(self, c) c:draw_image(0, 0, img, 0, 0, 16, 16, 1, false) end,
  }
  p.assets = fake
  p.renderer.assets = fake
  p.hud.assets = fake
  for _ = 1, 30 do
    calls = 0
    p:draw(canvas)
  end
  local visible_tiles = (1280 / (16 * 2)) * (720 / (16 * 2))
  H.truthy(calls > visible_tiles, "expected tiles plus sprites")
  H.truthy(calls < visible_tiles * 3,
    "draw call count " .. calls .. " suggests missing view culling")
end)