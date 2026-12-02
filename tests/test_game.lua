local H = require("tests.harness")
local game = require("game.game")
local input = require("engine.input")
local framebuffer = require("engine.render.framebuffer")
local log = require("engine.log")
local cultivation = require("game.cultivation.cultivation")
local world = require("game.world.world")

local bgRGB = 16
local worldRGB = 96
local debugRGB = 220
local originRGB = 230
local entityRGB = 80
local obstRGB = 105
local interactRGB = 150

local function player_entity(g)
  return g:world():entity(g:player_ref().id)
end

local function capture()
  local rec = { got = {} }
  function rec:handle(e) self.got[#self.got + 1] = e end
  return rec
end

local function count_interacted(got)
  local n = 0
  for _, e in ipairs(got) do
    if e.kind == world.Interacted then n = n + 1 end
  end
  return n
end

H.test("new game", function()
  local g = game.new()
  H.truthy(g)
  H.eq(g:ticks(), 0)
  H.truthy(g:camera_ref())
  local x, y = g:camera_ref():position()
  H.eq(x, 0)
  H.eq(y, 0)
end)

H.test("update increments tick counter", function()
  local g = game.new()
  for _ = 1, 100 do
    H.falsy(g:update(1 / 60, nil))
  end
  H.eq(g:ticks(), 100)
end)

H.test("game state is independent", function()
  local g1 = game.new()
  local g2 = game.new()
  for _ = 1, 50 do g1:update(1 / 60, nil) end
  for _ = 1, 30 do g2:update(1 / 60, nil) end
  H.eq(g1:ticks(), 50)
  H.eq(g2:ticks(), 30)
end)

H.test("draw does not mutate simulation state", function()
  local g = game.new()
  for _ = 1, 10 do g:update(1 / 60, nil) end
  local before = g:snapshot()
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  local after = g:snapshot()
  H.deep(after, before, "Draw mutated simulation state")
  H.eq(g:ticks(), 10)
  H.eq(canvas:pixel_at(5, 5).R, bgRGB)
end)

H.test("draw renders background", function()
  local g = game.new()
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  for _, p in ipairs({ { 1, 1 }, { 1278, 718 }, { 640, 100 } }) do
    H.eq(canvas:pixel_at(p[1], p[2]).R, bgRGB, string.format("(%d,%d)", p[1], p[2]))
  end
end)

H.test("draw renders world shape", function()
  local g = game.new()
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(720, 420).R, worldRGB)
  H.eq(canvas:pixel_at(650, 420).R, bgRGB)
end)

H.test("draw renders debug overlay", function()
  local g = game.new()
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(630, 360).R, debugRGB)
  H.eq(canvas:pixel_at(660, 399).R, originRGB)
end)

H.test("draw renders entity from world state", function()
  local g = game.new()
  local r = g:world():create_region("A")
  g:world():create_entity(r.id, 10, 10)
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(652, 372).R, entityRGB)
  H.eq(canvas:pixel_at(640, 100).R, bgRGB)
end)

H.test("draw camera zoom scales world shape", function()
  local g = game.new()
  g:camera_ref():set_zoom(2.5)
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(800, 480).R, worldRGB)
  H.eq(canvas:pixel_at(790, 490).R, worldRGB)
end)

H.test("draw camera position shifts world shape", function()
  local g = game.new()
  g:camera_ref():set_position(64, 48)
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(635, 355).R, worldRGB)
  H.eq(canvas:pixel_at(560, 300).R, originRGB)
end)

H.test("shutdown does not panic", function()
  local g = game.new()
  g:shutdown()
end)

H.test("game world survives save load", function()
  local g = game.new()
  local r = g:world():create_region("Jade Hollow")
  local id = g:world():create_entity(r.id, 7.5, -2.5)
  H.truthy(g:world():connect_regions(r.id, r.id))
  local data = g:save()

  local g2 = game.new()
  H.falsy(g2:load(data))
  local e = g2:world():entity(id)
  H.truthy(e)
  H.eq(e.x, 7.5)
  H.eq(e.y, -2.5)
  local r2 = g2:world():region(r.id)
  H.truthy(r2)
  H.eq(r2.name, "Jade Hollow")
  H.eq(g:save(), g2:save())
end)

H.test("player state", function()
  local g = game.new()
  local p = g:player_ref()
  H.eq(p.name, "Cultivator")
  H.truthy(p.alive)
  H.neq(p.id, 0)
  local e = g:world():entity(p.id)
  H.truthy(e)
  H.truthy(g:world():region(e.region))
  H.eq(e.x, 16)
  H.eq(e.y, 16)
end)

H.test("player moves right on key hold", function()
  local g = game.new()
  local start = player_entity(g).x
  local st = input.new_state()
  st:set_held(input.Key.D, true)
  for _ = 1, 10 do g:update(1 / 60, st) end
  H.near(player_entity(g).x, start + game.MoveSpeed * 10 / 60)
end)

H.test("player moves up with arrow keys", function()
  local g = game.new()
  local start = player_entity(g).y
  local st = input.new_state()
  st:set_held(input.Key.Up, true)
  for _ = 1, 5 do g:update(1 / 60, st) end
  H.near(player_entity(g).y, start - game.MoveSpeed * 5 / 60)
end)

H.test("single step moves exactly one fixed tick", function()
  local g = game.new()
  local start = player_entity(g).x
  local st = input.new_state()
  st:set_held(input.Key.Right, true)
  g:update(1 / 60, st)
  H.near(player_entity(g).x - start, game.MoveSpeed / 60)
  H.eq(g:ticks(), 1)
end)

H.test("pause stops player movement", function()
  local g = game.new()
  local before = player_entity(g)
  local bx, by = before.x, before.y
  g:pause()
  local st = input.new_state()
  st:set_held(input.Key.Right, true)
  for _ = 1, 30 do g:update(1 / 60, st) end
  H.eq(player_entity(g).x, bx)
  H.eq(player_entity(g).y, by)
  H.eq(g:ticks(), 0)
  g:resume()
  g:update(1 / 60, st)
  H.eq(g:ticks(), 1)
end)

H.test("player blocked by obstacle", function()
  local g = game.new()
  local home = player_entity(g).region
  g:world():create_obstacle(home, 26, 12, 4, 8)
  local st = input.new_state()
  st:set_held(input.Key.Right, true)
  for _ = 1, 120 do g:update(1 / 60, st) end
  local pos = player_entity(g)
  H.truthy(pos.x <= 25.5)
  H.truthy(pos.x >= 24)
  local last = pos.x
  for _ = 1, 30 do g:update(1 / 60, st) end
  H.eq(player_entity(g).x, last)
end)

H.test("player moves freely without obstacle", function()
  local g = game.new()
  local start = player_entity(g).x
  local st = input.new_state()
  st:set_held(input.Key.Right, true)
  for _ = 1, 30 do g:update(1 / 60, st) end
  H.near(player_entity(g).x, start + game.MoveSpeed * 0.5)
end)

H.test("camera follows player", function()
  local g = game.new()
  local st = input.new_state()
  st:set_held(input.Key.Right, true)
  for _ = 1, 60 do g:update(1 / 60, st) end
  local p = player_entity(g)
  local px, py = g:camera_ref():position()
  H.eq(px, p.x)
  H.eq(py, p.y)
end)

H.test("interaction in range emits event", function()
  local g = game.new()
  local home = player_entity(g).region
  g:world():create_interactable(home, "jade tablet", 16, 16, 3)
  local c = capture()
  g:world():entity_events():subscribe(function(e) c:handle(e) end)
  local st = input.new_state()
  g:update(1 / 60, st)
  st:set_held(input.Key.Space, true)
  g:update(1 / 60, st)
  g:update(1 / 60, st)
  H.eq(count_interacted(c.got), 1)
  H.eq(c.got[#c.got].kind, world.Interacted)
end)

H.test("interaction out of range no event", function()
  local g = game.new()
  local home = player_entity(g).region
  g:world():create_interactable(home, "far stone", 1000, 1000, 1)
  local c = capture()
  g:world():entity_events():subscribe(function(e) c:handle(e) end)
  local st = input.new_state()
  g:update(1 / 60, st)
  st:set_held(input.Key.Space, true)
  for _ = 1, 3 do g:update(1 / 60, st) end
  H.eq(count_interacted(c.got), 0)
end)

H.test("interaction edge triggered once", function()
  local g = game.new()
  local home = player_entity(g).region
  g:world():create_interactable(home, "jade tablet", 16, 16, 3)
  local c = capture()
  g:world():entity_events():subscribe(function(e) c:handle(e) end)
  local st = input.new_state()
  st:set_held(input.Key.Space, true)
  for _ = 1, 5 do g:update(1 / 60, st) end
  H.eq(count_interacted(c.got), 1)
end)

H.test("draw renders obstacle and interactable", function()
  local g = game.new()
  local home = player_entity(g).region
  g:world():create_obstacle(home, 70, 50, 8, 8)
  g:world():create_interactable(home, "marker", 100, 60, 3)
  local canvas = framebuffer.new(1280, 720)
  g:draw(canvas)
  H.eq(canvas:pixel_at(730, 426).R, obstRGB)
  H.eq(canvas:pixel_at(765, 435).R, interactRGB)
end)

H.test("player has cultivation state", function()
  local g = game.new()
  local c = g:player_ref():cultivation()
  H.truthy(c)
  H.eq(c.rank, cultivation.MinRank)
  H.eq(c.qi, cultivation.BaseQi)
  H.eq(g:cultivation(), c)
end)

H.test("cultivation state survives save load", function()
  local g = game.new()
  local c = g:player_ref():cultivation()
  c.rank = 6
  c:develop_path(cultivation.Path.Strength, 150)
  c:develop_path(cultivation.Path.Information, 90)
  local data = g:save()
  local g2 = game.new()
  H.falsy(g2:load(data))
  local c2 = g2:player_ref():cultivation()
  H.eq(c2.rank, 6)
  H.eq(c2.paths.strength, 150)
  H.eq(c2.paths.information, 90)
  H.eq(g:save(), g2:save())
end)

H.test("cultivate progresses player", function()
  local g = game.new()
  local before = g:player_ref():cultivation().time
  local amount, err = g:cultivate()
  H.falsy(err)
  H.eq(amount, cultivation.BreatheTimeGain)
  H.eq(g:player_ref():cultivation().time, before + cultivation.BreatheTimeGain)
  H.truthy(g:player_ref():cultivation().cap > before)
end)

H.test("develop path through game", function()
  local g = game.new()
  local c = g:player_ref():cultivation()
  local beforeQi = c.qi
  local amount, err = g:develop_path(cultivation.Path.Refinement, 70)
  H.falsy(err)
  H.eq(amount, 70)
  H.eq(c.paths.refinement, 70)
  H.eq(c.qi, beforeQi - 70)
end)

H.test("cultivation events emitted", function()
  local g = game.new()
  local c = capture()
  g:world():entity_events():subscribe(function(e) c:handle(e) end)
  g:develop_path(cultivation.Path.Information, 40)
  g:update(1 / 60, nil)
  g:update(1 / 60, nil)
  local developed = 0
  for _, e in ipairs(c.got) do
    if e.kind == "PathDeveloped" then
      developed = developed + 1
    elseif e.kind == "RankChanged" or e.kind == "CultivationProgressed" then
      H.truthy(false, "unexpected event " .. tostring(e.kind))
    end
  end
  H.eq(developed, 1)
end)

H.test("cultivate emits progress event", function()
  local g = game.new()
  local c = capture()
  g:world():entity_events():subscribe(function(e) c:handle(e) end)
  g:cultivate()
  g:update(1 / 60, nil)
  local count = 0
  for _, e in ipairs(c.got) do
    if e.kind == "CultivationProgressed" then
      count = count + 1
      H.eq(e.rank, cultivation.MinRank)
    end
  end
  H.eq(count, 1)
end)

H.test("init seeds demo world", function()
  local g = game.new()
  local logger = log.new("error")
  g:init({ log = logger, config = { ticks_per_second = 60 } })
  H.truthy(g.demo_seeded)
  H.truthy(g:world():region(g.demo_region_b))
  H.truthy(g:world():region(g.demo_region_c))
  H.truthy(g:world():entity(g.demo_entity))
end)