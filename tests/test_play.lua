local H = require("tests.harness")
local config = require("engine.config")
local input = require("engine.input")
local run = require("engine.run.engine")
local log = require("engine.log")
local play = require("game.play")
local paths = require("game.cultivation.paths")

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
  local c
  c = {
    width = 1280, height = 720,
    fill = function() end,
    fill_rect = function() calls.fill_rect = calls.fill_rect + 1 end,
    stroke_rect = function() end,
    draw_image = function() calls.draw_image = calls.draw_image + 1 end,
    print = function() calls.print = calls.print + 1 end,
    measure = function(text) return #tostring(text) * 7, 12 end,
  }
  return c, calls
end

local function fake_assets()
  local img = { width = 16, height = 24 }
  return {
    get = function() return img end,
    draw = function(self, canvas) canvas:draw_image(0, 0, img, 0, 0, 16, 16, 1, false) end,
    draw_char = function(self, canvas) canvas:draw_image(0, 0, img, 0, 0, 16, 24, 1, false) end,
    draw_tile = function(self, canvas) canvas:draw_image(0, 0, img, 0, 0, 16, 16, 1, false) end,
  }
end

H.test("play draws scene and hud without error", function()
  local p, e = boot()
  local fa = fake_assets()
  p.assets = fa
  p.renderer.assets = fa
  p.hud.assets = fa
  e.input:set_held(input.Key.D, true)
  for _ = 1, 5 do H.falsy(e:run_one_tick()) end
  local c, calls = stub_canvas()
  H.falsy(p:draw(c))
  H.truthy(calls.draw_image > 0, "expected tiles/sprites to be drawn")
  H.truthy(calls.print > 0, "expected hud text to be drawn")
end)

H.test("play boots in qinghe valley", function()
  local p = boot()
  H.eq(p:region_name(), "Qinghe Valley")
  H.truthy(p:player_entity())
  H.eq(p:player_name(), "Cultivator")
  local map = p:current_map()
  H.truthy(map)
  H.eq(map.name, "Qinghe Valley")
  H.truthy(#p:npcs() >= 1)
  local spawn_x, spawn_y = map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty)
  H.near(p:player_entity().x, spawn_x, 0.5)
  H.near(p:player_entity().y, spawn_y, 0.5)
end)

H.test("play movement changes position", function()
  local p, e = boot()
  local before = p:player_entity().x
  e.input:set_held(input.Key.D, true)
  for _ = 1, 30 do H.falsy(e:run_one_tick()) end
  H.truthy(p:player_entity().x > before)
  H.truthy(p.moving == false or p.dir == 2)
end)

H.test("play ability costs qi and spawns effects", function()
  local p, e = boot()
  local cult = p.g:cultivation()
  cult.paths:add(paths.Path.Strength, 20)
  cult.qi = 100
  local def = p.abilities:def_at(1)
  local fx = p.effects:count()
  e.input:set_held(input.Key.Number1, true)
  H.falsy(e:run_one_tick())
  H.truthy(p.abilities:remaining(def) > 0)
  H.eq(cult.qi, 100 - def.qi)
  H.truthy(p.effects:count() > fx)
end)

H.test("play status menu toggles and blocks", function()
  local p, e = boot()
  e.input:set_held(input.Key.Tab, true)
  H.falsy(e:run_one_tick())
  H.eq(p.menu, "status")
  e.input:set_held(input.Key.Tab, false)
  H.falsy(e:run_one_tick())
  e.input:set_held(input.Key.Tab, true)
  H.falsy(e:run_one_tick())
  H.eq(p.menu, "none")
end)

H.test("play region transition uses exits", function()
  local p, e = boot()
  local map = p:current_map()
  local exit = map.exits[1]
  p:place_player(map.name, map:tile_center(exit.tx), map:tile_center(exit.ty))
  p.exit_cool = 0
  H.falsy(e:run_one_tick())
  H.eq(p:region_name(), exit.target)
  H.truthy(p.exit_cool > 0)
end)

H.test("play reaches every region from the valley graph", function()
  local atlas = require("game.world.atlas")
  local p, e = boot()
  for _, key in ipairs(atlas.order) do
    local map = p:map_for_key(key)
    H.truthy(map, "missing map for " .. key)
    local region = p:world():region(p.region_ids[key])
    H.truthy(region, "missing region for " .. key)
  end
  local visited = 0
  local seen = {}
  local queue = { atlas.start }
  seen[atlas.start] = true
  while #queue > 0 do
    local key = table.remove(queue, 1)
    visited = visited + 1
    for _, other in ipairs(atlas.neighbors(key)) do
      if not seen[other] then
        seen[other] = true
        queue[#queue + 1] = other
      end
    end
  end
  H.eq(visited, #atlas.order, "every region must be reachable in the atlas graph")
  H.eq(#atlas.graph_reachable(), 0)
end)

H.test("play transition lands inside the destination map", function()
  local p, e = boot()
  local map = p:current_map()
  for _, exit in ipairs(map.exits) do
    local target = p:map_for_name(exit.target)
    H.truthy(target, exit.target .. " must exist")
    local entry
    for _, te in ipairs(target.exits) do
      if te.target == map.name then entry = te end
    end
    H.truthy(entry, exit.target .. " needs a return exit")
    p:place_player(map.name, map:tile_center(exit.tx), map:tile_center(exit.ty))
    p.exit_cool = 0
    H.falsy(e:run_one_tick())
    H.eq(p:region_name(), exit.target)
    local pos = p:player_entity()
    H.truthy(p:world():can_occupy(p:region_id(), pos.x, pos.y, 1, 1),
      "player landed inside collision at " .. exit.target)
    H.truthy(pos.x >= 0 and pos.y >= 0)
    H.truthy(pos.x <= target:pixel_width() and pos.y <= target:pixel_height())
    p:place_player("Qinghe Valley", map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty))
  end
end)

H.test("play save load round trip", function()
  local p = boot()
  p.hp = 42
  p.inventory:add("herb", "Spirit Herb", 3)
  local herbs = p.inventory:count("herb")
  local data = p:save()
  H.truthy(type(data) == "string")
  p.hp = 1
  p.inventory = require("game.inventory").new()
  H.falsy(p:load(data))
  H.eq(p.hp, 42)
  H.eq(p.inventory:count("herb"), herbs)
  H.truthy(p.inventory:has("herb"))
end)

H.test("play dodge key blocks movement for a moment", function()
  local p, e = boot()
  local before = p:player_entity().x
  e.input:set_held(input.Key.D, true)
  for _ = 1, 10 do H.falsy(e:run_one_tick()) end
  e.input:set_held(input.Key.D, false)
  H.truthy(p:player_entity().x > before)
  local moved = p:player_entity().x
  e.input:set_held(input.Key.K, true)
  H.falsy(e:run_one_tick())
  e.input:set_held(input.Key.K, false)
  H.truthy(p.dodging, "the dodge key must be wired to the dodge")
  e.input:set_held(input.Key.D, true)
  for _ = 1, 5 do H.falsy(e:run_one_tick()) end
  e.input:set_held(input.Key.D, false)
  H.eq(p:player_entity().x, moved, "movement is blocked while dodging")
  for _ = 1, 30 do H.falsy(e:run_one_tick()) end
  H.falsy(p.dodging, "the dodge ends on its own")
end)

H.test("play pause freezes both clocks", function()
  local p, e = boot()
  p:pause(true)
  H.truthy(p.paused)
  H.truthy(p.g.state.clock.paused)
  H.truthy(e.clock.paused)
  p:pause(false)
  H.falsy(p.paused)
  H.falsy(p.g.state.clock.paused)
  H.falsy(e.clock.paused)
end)

H.test("play escape closes menu then dialogue", function()
  local p = boot()
  p.menu = "status"
  H.truthy(p:on_escape())
  H.eq(p.menu, "none")
  p.dialogue:open("X", { "hi" })
  H.truthy(p:on_escape())
  H.falsy(p.dialogue.active)
  H.falsy(p:on_escape())
end)
H.test("play animation state changes with movement", function()
  local p, e = boot()
  local before = p.frame
  e.input:set_held(input.Key.D, true)
  for _ = 1, 10 do H.falsy(e:run_one_tick()) end
  H.truthy(p.moving or p.frame ~= before)
end)