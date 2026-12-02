local H = require("tests.harness")
local atlas = require("game.world.atlas")
local config = require("engine.config")
local input = require("engine.input")
local json = require("engine.json")
local log = require("engine.log")
local nav = require("game.world.nav")
local paths = require("game.cultivation.paths")
local play = require("game.play")
local run = require("engine.run.engine")
local tilemap = require("game.world.tilemap")
local tileset = require("game.world.tileset")

local function boot()
  local logger = log.new("error")
  local p = play.new({ logger = logger })
  local e, err = run.new(config.default(), { log = logger })
  H.falsy(err)
  H.falsy(e:init(p))
  e.game = p
  return p, e
end

local function stub_canvas()
  local calls = { draw_image = 0, fill_rect = 0, print = 0 }
  return {
    width = 1280, height = 720,
    calls = calls,
    fill = function() end,
    fill_rect = function() calls.fill_rect = calls.fill_rect + 1 end,
    stroke_rect = function() end,
    draw_image = function() calls.draw_image = calls.draw_image + 1 end,
    print = function() calls.print = calls.print + 1 end,
    measure = function() return 0, 0 end,
  }
end

local function current_key(p)
  return p.region_keys[p:region_id()]
end

local function route(p, key)
  local start = current_key(p)
  local parent = { [start] = start }
  local queue = { start }
  local head = 1
  while head <= #queue and parent[key] == nil do
    local cur = queue[head]
    head = head + 1
    for _, other in ipairs(atlas.neighbors(cur)) do
      if parent[other] == nil then
        parent[other] = cur
        queue[#queue + 1] = other
      end
    end
  end
  if parent[key] == nil then
    return nil
  end
  local order = {}
  local cur = key
  while cur ~= start do
    table.insert(order, 1, cur)
    cur = parent[cur]
  end
  return order
end

local function travel(p, key)
  if current_key(p) == key then
    return true
  end
  local order = route(p, key)
  if order == nil then
    return false
  end
  for _, hop in ipairs(order) do
    local map = p:map_for_key(hop)
    p:place_player(map.name, map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty))
    p.exit_cool = 0
    if current_key(p) ~= hop then
      return false
    end
  end
  return true
end

local function fake_assets()
  local img = { width = 16, height = 24 }
  return {
    get = function() return img end,
    draw = function(self, canvas, id, x, y, opts)
      canvas:draw_image(x, y, img, 0, 0, 16, 16, opts and opts.scale or 1, false)
    end,
    draw_char = function(self, canvas, id, dir, frame, x, y, scale, flip)
      canvas:draw_image(x, y, img, frame * 16, dir * 24, 16, 24, 1, false)
    end,
    draw_tile = function(self, canvas, index, x, y, scale)
      canvas:draw_image(x, y, img, index * 16, 0, 16, 16, 1, false)
    end,
  }
end

local function attach_fake_assets(p)
  local fa = fake_assets()
  p.assets = fa
  p.renderer.assets = fa
  p.hud.assets = fa
  return fa
end

local function walk(e, key, ticks)
  e.input:set_held(key, true)
  local err
  for _ = 1, ticks do
    err = e:run_one_tick()
    if err then
      break
    end
  end
  e.input:set_held(key, false)
  return err
end

local function walk_clear(e, p, key, ticks)
  local map = p:current_map()
  local err = walk(e, key, ticks)
  H.falsy(err)
  local pos = p:player_entity()
  local tx = math.floor(pos.x / tilemap.TILE) + 1
  local ty = math.floor(pos.y / tilemap.TILE) + 1
  H.falsy(map:tile_solid(tx, ty),
    string.format("player entered solid terrain at %d,%d", tx, ty))
  H.truthy(pos.x >= 0 and pos.y >= 0, "player left the map")
  H.truthy(pos.x <= map:pixel_width() and pos.y <= map:pixel_height(),
    "player walked past the map edge")
  H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
    "player came to rest inside collision")
  return { x = pos.x, y = pos.y, tx = tx, ty = ty }
end

H.test("smoke: headless boot applies default configuration", function()
  local cfg = config.default()
  H.eq(cfg.window_title, "Gem Cultivation")
  H.eq(cfg.window_width, 1280)
  H.eq(cfg.window_height, 720)
  H.eq(cfg.ticks_per_second, 60)
  H.eq(cfg.log_level, "info")
  local e, err = run.new(cfg, { log = log.new("error") })
  H.truthy(e, tostring(err))
  H.near(e.fixed_dt, 1 / 60, 1e-9)
  local p = boot()
  H.eq(p:region_name(), "Qinghe Valley")
  H.eq(p:player_name(), "Cultivator")
  for _, key in ipairs(atlas.order) do
    local map = p:map_for_key(key)
    H.truthy(map, key .. " must load at boot")
    H.eq(map.name, atlas.name(key))
  end
  local report = atlas.validate_all()
  for _, key in ipairs(atlas.order) do
    H.eq(#report[key], 0, key .. ": " .. table.concat(report[key], " | "))
  end
end)

H.test("smoke: headless frame loop renders and shuts down cleanly", function()
  local p, e = boot()
  attach_fake_assets(p)
  local canvas = stub_canvas()
  local err
  for frame = 1, 120 do
    e.input:set_held(input.Key.D, (frame % 40) < 20)
    e.input:set_held(input.Key.S, (frame % 60) < 30)
    err = e:advance(1 / 60)
    if err then
      break
    end
    if frame % 10 == 0 then
      err = p:draw(canvas)
      if err then
        break
      end
    end
  end
  H.falsy(err)
  H.truthy(e.clock.ticks > 100, "the fixed step loop must advance the engine clock")
  H.truthy(canvas.calls.draw_image > 0, "the frame loop must draw the scene")
  H.truthy(canvas.calls.print > 0, "the frame loop must draw the hud")
  p:pause(true)
  H.falsy(e:advance(1 / 60))
  H.falsy(p:pause(false))
  H.falsy(e:shutdown())
  H.falsy(p:shutdown())
end)

H.test("smoke: every region spawns the player on walkable ground", function()
  local p = boot()
  for _, key in ipairs(atlas.order) do
    local map = atlas.map(key)
    H.truthy(nav.point_clear(map, map.colliders, map.spawn.tx, map.spawn.ty, 10, 10),
      key .. " spawn tile is blocked")
    H.truthy(travel(p, key), "cannot travel to " .. key)
    H.eq(p:region_name(), map.name)
    local pos = p:player_entity()
    H.truthy(pos, key .. " must keep the player entity")
    H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
      key .. " spawns the player inside collision")
    H.truthy(p.populated[p:region_id()], key .. " must be populated on arrival")
  end
end)

H.test("smoke: exit transitions load the destination and keep state", function()
  local p, e = boot()
  local cult = p.g:cultivation()
  cult.paths:add(paths.Path.Strength, 120)
  cult.qi = 640
  p.hp = 73
  p.inventory:add("herb", "Spirit Herb", 7)
  local before = {
    hp = p.hp,
    qi = cult.qi,
    strength = cult.paths:get(paths.Path.Strength),
    herbs = p.inventory:count("herb"),
    quests = p.quests,
  }
  local map = p:current_map()
  local exit = map.exits[1]
  p:place_player(map.name, map:tile_center(exit.tx), map:tile_center(exit.ty))
  p.exit_cool = 0
  H.falsy(e:run_one_tick())
  H.eq(p:region_name(), exit.target)
  H.truthy(p.exit_cool > 0, "a transition must start the exit cooldown")
  local dest = p:map_for_name(exit.target)
  H.truthy(dest, "destination map must load")
  H.truthy(p.populated[p:region_id()], "destination must be populated")
  local pos = p:player_entity()
  H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
    "player landed inside collision")
  H.truthy(pos.x >= 0 and pos.y >= 0, "player landed off the map")
  H.truthy(pos.x <= dest:pixel_width() and pos.y <= dest:pixel_height(),
    "player landed past the map edge")
  H.eq(p.hp, before.hp)
  H.eq(cult.qi, before.qi)
  H.eq(cult.paths:get(paths.Path.Strength), before.strength)
  H.eq(p.inventory:count("herb"), before.herbs)
  H.eq(p.quests, before.quests)
end)

H.test("smoke: every exit works in both directions", function()
  local p, e = boot()
  local visited = { [p:region_name()] = true }
  for _, key in ipairs(atlas.order) do
    local map = p:map_for_key(key)
    H.truthy(travel(p, key), "cannot travel to " .. key)
    H.eq(p:region_name(), map.name)
    for _, exit in ipairs(map.exits) do
      local target = p:map_for_name(exit.target)
      H.truthy(target, exit.target .. " must load")
      local entry
      for _, te in ipairs(target.exits) do
        if te.target == map.name then
          entry = te
        end
      end
      H.truthy(entry, exit.target .. " needs a return exit for " .. map.name)
      p:place_player(map.name, map:tile_center(exit.tx), map:tile_center(exit.ty))
      p.exit_cool = 0
      H.falsy(e:run_one_tick())
      H.eq(p:region_name(), exit.target)
      visited[exit.target] = true
      local pos = p:player_entity()
      H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
        "player landed inside collision in " .. exit.target)
      H.falsy(e:run_one_tick(), "the exit cooldown must hold the player in place")
      H.eq(p:region_name(), exit.target)
      p:place_player(target.name, target:tile_center(entry.tx), target:tile_center(entry.ty))
      p.exit_cool = 0
      H.falsy(e:run_one_tick())
      H.eq(p:region_name(), map.name)
    end
  end
  local count = 0
  for _ in pairs(visited) do
    count = count + 1
  end
  H.eq(count, #atlas.order, "every region must be reachable through its exits")
end)

H.test("smoke: invalid transitions are refused", function()
  local p = boot()
  local w = p:world()
  local start = p:region_id()
  local player_id = p.g.player.id
  H.falsy(atlas.linked("qinghe", "library"), "the library is not adjacent to the valley")
  H.truthy(type(w:move_entity(player_id, p.region_ids.library)) == "string",
    "a move to an unconnected region must be refused")
  H.eq(p:player_entity().region, start)
  H.truthy(type(w:move_entity(player_id, 99999)) == "string",
    "a move to a missing region must be refused")
  H.eq(p:player_entity().region, start)
  H.eq(p:map_for_name("Nowhere At All"), nil)
  local pos = p:player_entity()
  p:place_player("Nowhere At All", pos.x, pos.y)
  H.eq(p:region_name(), "Qinghe Valley")
  H.eq(p:player_entity().x, pos.x)
  H.eq(p:player_entity().y, pos.y)
  p.exit_cool = 0
  H.falsy(p:check_exits())
  H.eq(p:region_name(), "Qinghe Valley")
end)

H.test("smoke: player cannot walk through terrain borders", function()
  local p, e = boot()
  H.truthy(travel(p, "library"), "cannot reach the sect library")
  local start_x = p:player_entity().x
  local start_y = p:player_entity().y
  local pos = walk_clear(e, p, input.Key.Left, 300)
  H.truthy(pos.x < start_x, "the player should have walked west")
  H.eq(pos.y, start_y, "a horizontal walk must not drift vertically")
  pos = walk_clear(e, p, input.Key.Right, 400)
  H.truthy(pos.x > start_x, "the player should have walked east")
  H.eq(pos.y, start_y)
  pos = walk_clear(e, p, input.Key.Up, 200)
  H.truthy(pos.y < start_y, "the player should have walked north")
  pos = walk_clear(e, p, input.Key.Down, 400)
  H.truthy(pos.y > start_y, "the player should have walked south")
  H.eq(p:region_name(), "Sect Library")
end)

H.test("smoke: solid props block the player without trapping it", function()
  local p, e = boot()
  local map = p:current_map()
  local w = p:world()
  local chosen, below
  for _, c in ipairs(map.colliders) do
    local cx = c.x + c.w / 2
    local under = c.y + c.h + 6
    local inside = c.y - 6
    if w:can_occupy(p:region_id(), cx, under, 1, 1)
      and not w:can_occupy(p:region_id(), cx, inside, 1, 1) then
      chosen = c
      below = under
      break
    end
  end
  H.truthy(chosen, "qinghe valley must have a solid prop with clear ground below it")
  local cx = chosen.x + chosen.w / 2
  p:place_player(map.name, cx, below)
  local pos = walk_clear(e, p, input.Key.Up, 90)
  H.truthy(pos.y < below, "the player should have walked toward the prop")
  H.truthy(pos.y > chosen.y,
    "the player walked into the prop collider at " .. tostring(chosen.y))
  local free = walk_clear(e, p, input.Key.Down, 90)
  H.truthy(free.y > pos.y, "the player must be able to walk away again")
  H.truthy(free.y >= below, "the player must get back to the clear ground below the prop")
  H.eq(p:region_name(), "Qinghe Valley")
end)

H.test("smoke: collision keeps the player on walkable tiles", function()
  local p, e = boot()
  local map = p:current_map()
  local start = { x = p:player_entity().x, y = p:player_entity().y }
  for _, key in ipairs({ input.Key.Up, input.Key.Down, input.Key.Left, input.Key.Right }) do
    walk_clear(e, p, key, 120)
  end
  local back = walk_clear(e, p, input.Key.Down, 120)
  H.truthy(back.y > start.y, "the player is never trapped by terrain")
  H.truthy(p:world():can_occupy(p:region_id(), back.x, back.y, 1, 1))
  H.eq(p:region_name(), "Qinghe Valley")
  H.eq(map.name, "Qinghe Valley")
end)

H.test("smoke: bridges are walkable while deep water blocks", function()
  local p, e = boot()
  local map = p:current_map()
  H.truthy(tileset.is_solid(tilemap.WATER))
  H.truthy(tileset.is_solid(tilemap.DEEP))
  H.truthy(tileset.is_solid(tilemap.ROCK))
  H.falsy(tileset.is_solid(tilemap.BRIDGE))
  H.falsy(tileset.is_solid(tilemap.PATH))
  local bx, by = map:tile_center(22), map:tile_center(37)
  H.eq(tileset.name_for(map:get(22, 37)), "bridge")
  H.falsy(map:solid_px(bx, by), "the bridge tile must not be solid")
  H.truthy(map:solid_px(map:tile_center(22), map:tile_center(35)),
    "the river beside the bridge must be solid")
  p:place_player(map.name, bx, by)
  H.truthy(p:world():can_occupy(p:region_id(), bx, by, 1, 1),
    "the bridge must accept the player")
  local pos = walk_clear(e, p, input.Key.Up, 90)
  H.truthy(pos.y < by, "the player should have walked north across the bridge")
  H.truthy(not map:solid_px(pos.x, pos.y), "the player left the bridge into water")
  pos = walk_clear(e, p, input.Key.Down, 120)
  H.truthy(pos.y >= by, "the player must not walk south past the cliff")
  H.eq(p:region_name(), "Qinghe Valley")
end)

H.test("smoke: creature pursuit stays inside walkable ground", function()
  local p, e = boot()
  local cr = p:creatures()[1]
  H.truthy(cr, "the starting region must have creatures")
  for _ = 1, 240 do
    H.falsy(e:run_one_tick())
    local pos = p:player_entity()
    H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
      "a creature pushed the player into collision")
    local map = p:current_map()
    H.falsy(map:tile_solid(math.floor(cr.x / tilemap.TILE) + 1,
      math.floor(cr.y / tilemap.TILE) + 1), "a creature entered solid terrain")
  end
end)

H.test("smoke: save and reload preserve progression and location", function()
  local p = boot()
  H.truthy(travel(p, "sect"), "cannot reach the skyreach sect")
  local cult = p.g:cultivation()
  cult.paths:add(paths.Path.Refinement, 90)
  cult.qi = 512
  p.hp = 61
  p.inventory:add("shard", "Jade Shard", 4)
  p.equipment:equip("weapon", { id = "shard", name = "Jade Shard", str = 3 })
  p:update_quest_progress("gather_herb", 2)
  local pos = p:player_entity()
  local snapshot = {
    region = p:region_name(),
    x = pos.x, y = pos.y,
    hp = p.hp,
    qi = cult.qi,
    refinement = cult.paths:get(paths.Path.Refinement),
    rank = cult.rank,
    herbs = p.inventory:count("herb"),
    shards = p.inventory:count("shard"),
    active_quest = p.active_quest,
    weapon = p.equipment:get("weapon").id,
  }
  local data = p:save()
  H.eq(type(data), "string")
  local decoded = json.decode(data)
  H.eq(decoded.version, 1)
  local p2 = boot()
  H.falsy(p2:load(data))
  local pos2 = p2:player_entity()
  local cult2 = p2.g:cultivation()
  H.eq(p2:region_name(), snapshot.region)
  H.eq(pos2.x, snapshot.x)
  H.eq(pos2.y, snapshot.y)
  H.eq(p2.hp, snapshot.hp)
  H.eq(cult2.qi, snapshot.qi)
  H.eq(cult2.paths:get(paths.Path.Refinement), snapshot.refinement)
  H.eq(cult2.rank, snapshot.rank)
  H.eq(p2.inventory:count("herb"), snapshot.herbs)
  H.eq(p2.inventory:count("shard"), snapshot.shards)
  H.eq(p2.active_quest, snapshot.active_quest)
  local weapon = p2.equipment:get("weapon")
  H.truthy(weapon, "equipped gear must survive a save")
  H.eq(weapon.id, snapshot.weapon)
  H.truthy(p2:world():can_occupy(p2:region_id(), pos2.x, pos2.y, 1, 1),
    "a reloaded player must stand on walkable ground")
  local again = p2:save()
  local p3 = boot()
  H.falsy(p3:load(again))
  H.eq(p3:region_name(), snapshot.region)
  H.eq(p3.inventory:count("shard"), snapshot.shards)
  H.eq(p3.g:cultivation().rank, snapshot.rank)
end)

H.test("smoke: malformed saves are rejected without losing state", function()
  local p = boot()
  p.hp = 55
  local err = p:load("not json at all")
  H.truthy(type(err) == "string", "garbage must be rejected")
  err = p:load(json.encode({ version = 1 }))
  H.truthy(type(err) == "string", "a save without game state must be rejected")
  err = p:load(json.encode({ version = 99, game = "{}" }))
  H.truthy(type(err) == "string", "an unsupported save version must be rejected")
  H.eq(p.hp, 55)
  H.truthy(p:region_name() ~= "?")
  err = p:load(json.encode({ version = 1, game = "{bad", hp = -5 }))
  H.truthy(type(err) == "string", "a broken payload must be rejected")
  H.eq(p.hp, 55)
end)

H.test("smoke: legacy save files load and round trip", function()
  local path = os.getenv("GEM_LEGACY_SAVE")
  if not path then
    io.write("note: GEM_LEGACY_SAVE not set, legacy save check skipped\n")
    return
  end
  local f = io.open(path, "rb")
  H.truthy(f, "legacy save " .. path .. " must be readable")
  if not f then
    return
  end
  local data = f:read("*a")
  f:close()
  local decoded = json.decode(data)
  H.truthy(decoded, "legacy save must decode as json")
  H.eq(decoded.version, 1)
  H.eq(type(decoded.game), "string")
  local legacy = json.decode(decoded.game)
  H.truthy(legacy and legacy.state, "legacy save must embed a game state")
  local herbs, shards, quests = 0, 0, 0
  for _, item in ipairs(decoded.inventory or {}) do
    if item.id == "herb" then
      herbs = item.count
    elseif item.id == "shard" then
      shards = item.count
    end
  end
  for _ in ipairs(decoded.quests or {}) do
    quests = quests + 1
  end
  local rank = legacy.state.player.cult.rank
  local qi = legacy.state.player.cult.qi
  local saved_entity = legacy.state.world.entities[tostring(legacy.state.player.id)]
  local region_id = saved_entity and saved_entity.region

  local p = boot()
  H.falsy(p:load(data), "legacy save must load without error")
  H.eq(p.inventory:count("herb"), herbs)
  H.eq(p.inventory:count("shard"), shards)
  local loaded_quests = 0
  for _ in pairs(p.quests) do
    loaded_quests = loaded_quests + 1
  end
  H.eq(loaded_quests, quests)
  H.eq(p.active_quest, decoded.active_quest)
  H.eq(p.hp, decoded.hp)
  H.eq(p.g:cultivation().rank, rank)
  H.eq(p.g:cultivation().qi, qi)
  local pos = p:player_entity()
  H.truthy(pos, "the player entity must survive a legacy load")
  H.truthy(p:region_id() == region_id, "the player must stay in the saved region")
  H.eq(p:region_name(), p:world():region(p:region_id()).name)
  H.truthy(p:current_map(), "a legacy load must resolve a map")
  H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
    "a legacy load must leave the player on walkable ground")
  for _, key in ipairs(atlas.order) do
    local region = p:world():region(p.region_ids[key])
    H.truthy(region, key .. " region must exist after a legacy load")
    H.eq(region.name, atlas.name(key))
  end
  H.truthy(travel(p, "qinghe"), "the migrated graph must stay connected")
  local moved = p:save()
  local p2 = boot()
  H.falsy(p2:load(moved))
  H.eq(p2:region_name(), "Qinghe Valley")
  H.eq(p2.inventory:count("herb"), herbs)
  H.eq(p2.inventory:count("shard"), shards)
  H.eq(p2.g:cultivation().rank, rank)
  H.eq(p2.hp, decoded.hp)
end)