local H = require("tests.harness")
local config = require("engine.config")
local run = require("engine.run.engine")
local log = require("engine.log")
local play = require("game.play")
local paths = require("game.cultivation.paths")

local function boot(region)
  local logger = log.new("error")
  local p = play.new({ logger = logger })
  local e, err = run.new(config.default(), { log = logger })
  H.falsy(err)
  H.falsy(e:init(p))
  e.game = p
  if region and region ~= "The Jade Shore" then
    local m = p.maps[region]
    p:place_player(region, (m.spawn.tx - 1) * 16 + 8, (m.spawn.ty - 1) * 16 + 8)
    p.exit_cool = 0
  end
  return p, e
end

local function first_npc(p)
  for _, npc in ipairs(p:npcs()) do
    return npc
  end
end

local function find_interactable(p, kind)
  local dev = p:world()
  local map = p:current_map()
  local rid = p:region_id()
  for _, d in ipairs(map.interactables) do
    if kind == nil or d.kind == kind then
      for _, it in pairs(dev.interactables) do
        if it.region == rid and it.name == d.name then
          return it, d
        end
      end
    end
  end
end

H.test("talking to an npc opens dialogue", function()
  local p = boot()
  local npc = first_npc(p)
  H.truthy(npc, "expected an npc")
  p:place_player(p:region_name(), npc.x, npc.y)
  p:try_use()
  H.truthy(p.dialogue.active)
  H.eq(p.dialogue.speaker, npc.name)
  while p.dialogue:current() do p.dialogue:advance() end
  H.falsy(p.dialogue.active)
end)

H.test("gathering an interactable grants herb and healing", function()
  local p = boot()
  local it = find_interactable(p, "gather")
  H.truthy(it, "expected a gather interactable")
  local before = p.inventory:count("herb")
  local heal = p.g:cultivation().paths:get(paths.Path.Healing)
  p:place_player(p:region_name(), it.x, it.y)
  p:try_use()
  H.eq(p.inventory:count("herb"), before + 1)
  H.eq(p.g:cultivation().paths:get(paths.Path.Healing), heal + 3)
end)

H.test("shrine restores hp and adds wisdom", function()
  local p = boot()
  local it = find_interactable(p, "shrine")
  H.truthy(it, "expected a shrine")
  p.hp = 10
  local wis = p.g:cultivation().paths:get(paths.Path.Wisdom)
  p:place_player(p:region_name(), it.x, it.y)
  p:try_use()
  H.eq(p.hp, p.max_hp)
  H.eq(p.g:cultivation().paths:get(paths.Path.Wisdom), wis + 2)
end)

H.test("spirit palm damages and kills a nearby creature", function()
  local p = boot()
  local cult = p.g:cultivation()
  cult.paths:add(paths.Path.Strength, 480)
  cult.qi = 1000
  local cr = p:creatures()[1]
  H.truthy(cr, "expected a creature")
  p:place_player(p:region_name(), cr.x, cr.y)
  local herbs = p.inventory:count("herb")
  p:use_ability(1)
  H.falsy(cr.alive)
  H.eq(p.inventory:count("herb"), herbs + 1)
end)

H.test("creature contact damages player and downs respawn", function()
  local p = boot()
  local cr
  for _, c in pairs(p.creature_by_id) do
    if c.region == p:region_id() then cr = c break end
  end
  p:place_player(p:region_name(), cr.x, cr.y)
  cr.cooldown = 0
  p.hp = 1
  p:update_creatures(0.1)
  H.eq(p.hp, p.max_hp)
  H.truthy(p:player_entity())
end)

H.test("meditation channels, blocks movement and breaks through", function()
  local p, e = boot()
  local cult = p.g:cultivation()
  local before = p._rank
  e.input:set_held(require("engine.input").Key.C, true)
  H.falsy(e:run_one_tick())
  e.input:set_held(require("engine.input").Key.C, false)
  H.truthy(cult.act.active, "expected meditation channel active")
  H.truthy(p.meditating)
  local x = p:player_entity().x
  e.input:set_held(require("engine.input").Key.D, true)
  for _ = 1, 3 do H.falsy(e:run_one_tick()) end
  H.eq(p:player_entity().x, x, "movement should be blocked while meditating")
  e.input:set_held(require("engine.input").Key.D, false)
  for _ = 1, 4 do H.falsy(e:run_one_tick()) end
  H.eq(cult.rank, before + 1)
  H.falsy(p.meditating)
  local found = false
  for _, t in ipairs(p:toasts()) do
    if t.text:find("Breakthrough") then found = true end
  end
  H.truthy(found, "expected a breakthrough toast")
end)

H.test("ward reduces incoming damage", function()
  local p = boot()
  local cr
  for _, c in pairs(p.creature_by_id) do
    if c.region == p:region_id() then cr = c break end
  end
  p:place_player(p:region_name(), cr.x, cr.y)
  p.hp = 100
  p.ward = 5
  cr.cooldown = 0
  p:update_creatures(0.1)
  H.eq(p.hp, 98)
end)