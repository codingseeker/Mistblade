



local input = require("engine.input")
local json = require("engine.json")
local game = require("game.game")
local tilemap = require("game.world.tilemap")
local atlas = require("game.world.atlas")
local builder = require("game.world.builder")
local paths = require("game.cultivation.paths")
local capability = require("game.cultivation.capability")
local abilities = require("game.abilities")
local dialogue = require("game.dialogue")
local inventory = require("game.inventory")
local effects = require("game.effects")
local assets = require("game.render.assets")
local renderer = require("game.render.renderer")
local hud = require("game.render.hud")
local palette = require("game.render.palette")
local quest = require("game.quest")
local equipment = require("game.equipment")

local M = {}

local Key = input.Key
local P = paths.Path

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local NPC_DIALOGUE = {
  ["Shore Fisher"] = {
    "The tide carries jade dust from the deep veins.",
    "Gather a few shards and your Refinement path will stir.",
  },
  ["Gardener Lin"] = {
    "Herbs grow where qi pools. Press Space at a patch to gather.",
    "The elder by the shrine can teach you more.",
  },
  ["Elder Shen"] = {
    "You carry a quiet flame, young cultivator.",
    "Face the wild beasts to temper your Strength.",
    "Meditate with C to draw in the world's breath.",
  },
  ["Wanderer Yu"] = {
    "Beasts here have tasted jade and grown fierce.",
    "Strike with 1, ward with 2, and mend with 5.",
    "Return whole, or not at all.",
  },
}

local LORE = {
  ["jade tablet"] = {
    "The tablet reads: 'Six paths, one river; refine the self to cross.'",
  },
  ["ancient stele"] = {
    "Both sides are worn smooth, but the base still holds a warm spark.",
    "Wisdom grows when the mind is still. (3) Insight.",
  },
}

local Play = {}
Play.__index = Play

function M.new(opts)
  opts = opts or {}
  local g = game.new()
  g.demo_seeded = true
  local self = setmetatable({
    g = g,
    game = g,
    rng = opts.rng,
    effects = effects.new(),
    dialogue = dialogue.new(),
    inventory = inventory.new(),
    menu = "none",
    paused = false,
    hp = 100,
    max_hp = 100,
    stamina = 100,
    max_stamina = 100,
    ward = 0,
    sense = 0,
    reveal = 0,
    anim_t = 0,
    dir = 0,
    frame = 0,
    moving = false,
    exit_cool = 0,
    prev = {},
    _rank = 1,
    medit_t = 0,
    meditating = false,
    _toasts = {},
    npc_by_id = {},
    creature_by_id = {},
    view_w = 1280,
    view_h = 720,
    quests = {},
    active_quest = nil,
    region_ids = {},
    region_keys = {},
    populated = {},
    npc_cache = {},
    creature_cache = {},
    equipment = equipment.new(),
    attacking = false,
    attack_t = 0,
    dodging = false,
    dodge_t = 0,
    hit_id = 0,
    combat_events = {},
  }, Play)
  self.assets = assets.new({ logger = opts.logger })
  self.renderer = renderer.new(self.assets)
  self.hud = hud.new(self.assets)
  self.abilities = abilities.new(g)
  return self
end

function Play:world()
  return self.g:world()
end

function Play:attach_world_hooks()
  local w = self:world()
  w.solid_at = function(region_id, x, y)
    local m = self:map_for_region(region_id)
    return m ~= nil and m:solid_px(x, y)
  end
end

function Play:key_for_region(region_id)
  return self.region_keys[region_id]
end

function Play:map_for_region(region_id)
  local key = self.region_keys[region_id]
  if not key then
    return nil
  end
  local map = atlas.cached(key)
  if map == nil then
    map = atlas.map(key)
  end
  self.maps_by_region = self.maps_by_region or {}
  self.maps_by_region[region_id] = map
  return map
end

function Play:map_for_key(key)
  local region_id = self.region_ids[key]
  if not region_id then
    return nil
  end
  return self:map_for_region(region_id)
end

function Play:map_for_name(name)
  local key = atlas.key_for_name(name)
  if not key then
    return nil
  end
  return self:map_for_key(key)
end

function Play:poi_pixels(map, tx, ty)
  return map:tile_center(tx), map:tile_center(ty)
end

function Play:populate(region_id)
  if self.populated[region_id] then
    return
  end
  local w = self:world()
  local map = self:map_for_region(region_id)
  if not map then
    return
  end
  self.populated[region_id] = true
  map:add_obstacles(w, region_id)
  for _, it in ipairs(map.interactables) do
    w:create_interactable(region_id, it.name, it.x, it.y, it.radius)
  end
  for _, npc in ipairs(map.npcs) do
    local px, py = self:poi_pixels(map, npc.tx, npc.ty)
    local id = w:create_entity(region_id, px, py)
    self.npc_by_id[id] = {
      id = id, role = npc.role, name = npc.name, region = region_id,
      x = px, y = py, lines = npc.lines,
      dir = ({ down = 0, left = 1, right = 2, up = 3 })[npc.facing] or 0,
      frame = 0, flip = false, move_dir = 0,
    }
  end
  for _, cr in ipairs(map.creatures) do
    local px, py = self:poi_pixels(map, cr.tx, cr.ty)
    local id = w:create_entity(region_id, px, py)
    self.creature_by_id[id] = {
      id = id, role = cr.role, region = region_id,
      x = px, y = py, home_x = px, home_y = py,
      hp = cr.role == "spirit" and 24 or 40, max_hp = cr.role == "spirit" and 24 or 40,
      speed = cr.role == "spirit" and 26 or 34,
      aggro = cr.role == "spirit" and 40 or 56,
      frame = 0, frame_t = 0, cooldown = 0, alive = true,
    }
  end
  self:invalidate_lists(region_id)
end

function Play:invalidate_lists(region_id)
  self.npc_cache[region_id] = nil
  self.creature_cache[region_id] = nil
end

function Play:enter_region(region_id)
  self:populate(region_id)
  local w = self:world()
  local p = self:player_entity()
  local map = self:map_for_region(region_id)
  if p and map and map.spawn then
    if not w:can_occupy(region_id, p.x, p.y, 1, 1) then
      w:set_entity_position(p.id, map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty))
    end
  end
  self:clamp_camera()
end

function Play:player_entity()
  return self:world():entity(self.g.player.id)
end

function Play:region_id()
  local p = self:player_entity()
  return p and p.region or self.g.spawn_region
end

function Play:region_name()
  local r = self:world():region(self:region_id())
  return r and r.name or "?"
end

function Play:current_map()
  return self:map_for_region(self:region_id())
end

function Play:player_name()
  return self.g.player.name
end



function Play:init(engine)
  self.engine = engine
  self.logger = engine and engine.log or nil
  self.view_w = engine and engine.config.window_width or self.view_w
  self.view_h = engine and engine.config.window_height or self.view_h
  self.g:init(engine)

  self.maps = {}
  self.maps_by_region = {}
  self:create_regions()

  self:attach_world_hooks()
  self.g.demo_seeded = false

  local start_map = self:map_for_key(atlas.start)
  local spawn = start_map.spawn
  self:place_player(start_map.name, start_map:tile_center(spawn.tx), start_map:tile_center(spawn.ty))

  local cam = self.g:camera_ref()
  cam:set_zoom(2.0)
  self:clamp_camera()

  self.inventory:add("herb", "Spirit Herb", 2)
  self.inventory:add("shard", "Jade Shard", 1)
  self._rank = self.g:cultivation().rank
  self.medit_t = 0
  self.meditating = false
  do
    local q1 = require("game.quest").new("hunt_beasts", "Hunt the Beasts", {{key="kill_beast", required=2}}, {{item="herb", count=3}})
    self:add_quest(q1)
    local q2 = require("game.quest").new("valley_herbs", "Valley Errands", {{key="gather_herb", required=3}}, {{item="shard", count=2}})
    self:add_quest(q2)
  end
  self:toast("Explore Qinghe Valley. Space to interact.")
  return nil
end

function Play:create_regions()
  local w = self:world()
  self.region_ids = {}
  self.region_keys = {}
  self.maps_by_region = {}
  local start_name = atlas.name(atlas.start)
  local spawn_region = w:region(self.g.spawn_region)
  if spawn_region == nil then
    spawn_region = w:create_region(start_name)
    self.g.spawn_region = spawn_region.id
  end
  spawn_region.name = start_name
  for _, key in ipairs(atlas.order) do
    local name = atlas.name(key)
    local region = spawn_region
    if name ~= start_name then
      region = w:create_region(name)
    end
    self.region_ids[key] = region.id
    self.region_keys[region.id] = key
  end
  self:connect_graph()
end

function Play:connect_graph()
  local w = self:world()
  for _, region in pairs(w.regions) do
    region.connections = {}
  end
  for _, link in ipairs(atlas.links) do
    local a, b = self.region_ids[link[1]], self.region_ids[link[2]]
    if a and b then
      w:connect_regions(a, b)
    end
  end
end

function Play:reconcile_world()
  local w = self:world()
  self:migrate_regions()
  self:attach_world_hooks()
  local player_id = self.g.player and self.g.player.id
  local keep = {}
  if player_id and w:exists(player_id) then
    keep[player_id] = true
  end
  for id in pairs(w.entities) do
    if not keep[id] then
      w:remove_entity(id)
    end
  end
  self.npc_by_id = {}
  self.creature_by_id = {}
  self.populated = {}
  self.npc_cache = {}
  self.creature_cache = {}
  w.obstacles = {}
  w.interactables = {}
  local rid = self:region_id()
  if not w:region(rid) then
    rid = self.region_ids[atlas.start]
    local p = self:player_entity()
    if p then
      w:set_entity_position(p.id, 0, 0)
      w:move_entity(p.id, rid)
    end
  end
  self:populate(rid)
  self:enter_region(rid)
  self.npc_cache = {}
  self.creature_cache = {}
end

function Play:migrate_regions()
  local w = self:world()
  local by_name = {}
  for _, region in pairs(w.regions) do
    by_name[region.name] = region.id
  end
  for _, key in ipairs(atlas.order) do
    local name = atlas.name(key)
    local id = by_name[name]
    if not id then
      for legacy_name, legacy_key in pairs(atlas.legacy) do
        if legacy_key == key and by_name[legacy_name] then
          id = by_name[legacy_name]
          w:region(id).name = name
          break
        end
      end
    end
    if not id then
      id = w:create_region(name).id
    end
    self.region_ids[key] = id
    self.region_keys[id] = key
  end
  self:connect_graph()
end

function Play:place_player(region_name, x, y)
  local w = self:world()
  local key = atlas.key_for_name(region_name)
  local rid = key and self.region_ids[key] or nil
  if not rid then return end
  if self:region_id() ~= rid then
    local err = w:move_entity(self.g.player.id, rid)
    if err then
      self:toast("The way is closed.", palette.hp)
      return
    end
  end
  w:set_entity_position(self.g.player.id, x, y)
  self:enter_region(rid)
end

function Play:clamp_camera()
  local map = self:map_for_region(self:region_id())
  local cam = self.g:camera_ref()
  if not map then return end
  local half_w = self.view_w / (2 * cam.zoom)
  local half_h = self.view_h / (2 * cam.zoom)
  local mw = map:pixel_width()
  local mh = map:pixel_height()
  if mw <= half_w * 2 then
    cam.x = mw / 2
  else
    cam.x = clamp(cam.x, half_w, mw - half_w)
  end
  if mh <= half_h * 2 then
    cam.y = mh / 2
  else
    cam.y = clamp(cam.y, half_h, mh - half_h)
  end
end



function Play:toast(text, color)
  self._toasts[#self._toasts + 1] = { text = text, color = color, life = 3.0 }
end

function Play:toasts()
  return self._toasts
end

local function dist2(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return dx * dx + dy * dy
end

function Play:npcs()
  local rid = self:region_id()
  local cached = self.npc_cache[rid]
  if cached then
    return cached
  end
  local out = {}
  for _, npc in pairs(self.npc_by_id) do
    if npc.region == rid then
      out[#out + 1] = npc
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  self.npc_cache[rid] = out
  return out
end

function Play:creatures()
  local rid = self:region_id()
  local cached = self.creature_cache[rid]
  if cached then
    return cached
  end
  local out = {}
  for _, cr in pairs(self.creature_by_id) do
    if cr.region == rid then
      out[#out + 1] = cr
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  self.creature_cache[rid] = out
  return out
end

function Play:player_view()
  local p = self:player_entity()
  local x, y = 0, 0
  if p then x, y = p.x, p.y end
  return { x = x, y = y, dir = self.dir, frame = self.frame, flip = false }
end

function Play:region_sky_color(map)
  if map and map.sky then
    return map.sky
  end
  if map and map.kind == "valley" then
    return { R = 96, G = 142, B = 178, A = 255 }
  end
  return { R = 74, G = 124, B = 58, A = 255 }
end

function Play:nearest_npc(rx, ry, radius)
  local best, best_d = nil, radius * radius
  for _, npc in pairs(self.npc_by_id) do
    if npc.region == self:region_id() then
      local d = dist2(npc.x, npc.y, rx, ry)
      if d < best_d then
        best, best_d = npc, d
      end
    end
  end
  return best
end

function Play:nearest_interactable(rx, ry)
  return self:world():nearest_interactable(self:region_id(), rx, ry)
end


function Play:focus()
  if self.dialogue.active or self.menu ~= "none" then
    return nil
  end
  local p = self:player_entity()
  if not p then return nil end
  local npc = self:nearest_npc(p.x, p.y, 26)
  local it, _, ok = self:nearest_interactable(p.x, p.y)
  local nd = npc and dist2(p.x, p.y, npc.x, npc.y) or math.huge
  local id = (ok and it) and dist2(p.x, p.y, it.x, it.y) or math.huge
  if npc and nd <= id then
    return "npc", npc
  end
  if ok and it then
    return "interactable", it
  end
  return nil
end

function Play:prompt()
  local kind, target = self:focus()
  if kind == "npc" then
    return "[Space] Talk to " .. target.name
  end
  if kind == "interactable" then
    return "[Space] " .. target.name
  end
  return nil
end



function Play:update_meditation(dt)
  local cult = self.g:cultivation()
  local p = self:player_entity()
  if cult.act.active then
    if not self.meditating then
      self.meditating = true
      self.medit_t = 0
      self:toast("You settle into meditation...", palette.qi)
    end
    self.medit_t = self.medit_t - dt
    if self.medit_t <= 0 and p then
      self.medit_t = 0.16
      self.effects:particle("effect_qi", p.x + (self:rand() - 0.5) * 12, p.y - 2,
        { vy = -20, life = 0.8, scale = 0.9 })
    end
  elseif self.meditating then
    self.meditating = false
  end

  if cult.rank > self._rank then
    self._rank = cult.rank
    if p then
      self.effects:burst({ "effect_star", "effect_mote" }, p.x, p.y - 8,
        { count = 16, speed = 34, life = 1.0 })
      self.effects:ring("effect_ring_gold", p.x, p.y, { life = 0.8, scale = 1.2, grow = 6 })
      self.effects:float("Rank " .. cult.rank, p.x, p.y - 30, palette.gold)
    end
    self:toast("Breakthrough! Rank " .. cult.rank, palette.gold)
  end
end

function Play:rand()
  if self.rng then return self.rng() end
  return math.random()
end



function Play:use_ability(index)
  local def, reason = self.abilities:trigger(index)
  if not def then
    self:toast(def == nil and (reason or "cannot use") or "", palette.hp)
    return
  end
  local p = self:player_entity()
  local cx, cy = p.x, p.y
  if def.kind == "strike" then
    local ox, oy = 0, 0
    if self.dir == 0 then oy = 16 elseif self.dir == 3 then oy = -16
    elseif self.dir == 1 then ox = -16 else ox = 16 end
    self.effects:burst({ "effect_spark" }, cx + ox, cy + oy, { count = 8, speed = 70, life = 0.4, scale = 1 })
    self.effects:particle("effect_slash", cx + ox, cy + oy, { life = 0.25, scale = 1.4 })
    local dmg = abilities.strike_damage(self.g:cultivation())
    if def.id == "qi_burst" then dmg = dmg * 1.6 end
    self:hit_creatures(cx, cy, 42, dmg)
  elseif def.kind == "ward" then
    self.ward = def.duration
    self.effects:ring("effect_ring", cx, cy, { life = 0.5, scale = 1.2, grow = 5 })
    self:toast("Jade Ward raised", palette.jade)
  elseif def.kind == "reveal" then
    self.reveal = def.duration
    self.effects:particle("effect_star", cx, cy - 20, { life = 0.6, scale = 1.5 })
    self:toast("Insight sharpens your senses", palette.path[P.Wisdom + 1])
  elseif def.kind == "refine" then
    self.g:cultivation().paths:add(P.Refinement, def.gain)
    self.effects:burst({ "effect_qi", "effect_mote" }, cx, cy - 8, { count = 10, speed = 26, life = 0.7 })
    self:toast("Refined +" .. def.gain .. " refinement", palette.path[P.Refinement + 1])
  elseif def.kind == "heal" then
    self.hp = math.min(self.max_hp, self.hp + def.amount)
    self.effects:burst({ "effect_spark", "effect_star" }, cx, cy - 10, { count = 8, speed = 30, life = 0.7 })
    self.effects:float("+" .. def.amount, cx, cy - 22, palette.jade_soft)
    self:toast("Mended", palette.jade)
  elseif def.kind == "sense" then
    self.sense = def.duration
    self.effects:ring("effect_ring_gold", cx, cy, { life = 0.7, scale = 1.5, grow = 6 })
    self:toast("Spirit Sense: beings revealed", palette.gold)
  end
end

function Play:hit_creatures(x, y, radius, dmg)
  local r2 = radius * radius
  for _, cr in pairs(self.creature_by_id) do
    if cr.alive and cr.region == self:region_id() and dist2(cr.x, cr.y, x, y) <= r2 then
      cr.hp = cr.hp - dmg
      self.effects:burst({ "effect_spark" }, cr.x, cr.y - 8, { count = 5, speed = 50, life = 0.35 })
      self.effects:float(tostring(dmg), cr.x, cr.y - 24, palette.xp)
      if cr.hp <= 0 then
        self:kill_creature(cr)
      end
    end
  end
end

function Play:kill_creature(cr)
  cr.alive = false
  self:world():remove_entity(cr.id)
  self:invalidate_lists(cr.region)
  self.g:cultivation().paths:add(P.Strength, 4)
  self.effects:burst({ "effect_smoke", "effect_star" }, cr.x, cr.y, { count = 12, speed = 40, life = 0.7 })
  self.inventory:add("herb", "Spirit Herb", 1)
  self:update_quest_progress("kill_beast", 1)
  self:update_quest_progress("kills", 1)
  self:toast("Beast subdued. +4 Strength, +1 Spirit Herb", palette.xp)
end

function Play:interact_with(kind, name, x, y)
  if kind == "lore" then
    local lines = LORE[name] or { "The markings are too worn to read." }
    self.dialogue:open(name, lines)
  elseif kind == "spring" then
    self.hp = self.max_hp
    self.g:cultivation().qi = math.min(1000, self.g:cultivation().qi + 300)
    self.effects:burst({ "effect_mote", "effect_spark" }, x, y, { count = 14, speed = 24, life = 0.9 })
    self.dialogue:open("Spirit Spring", { "Cool water restores body and qi." })
  elseif kind == "gather" then
    self.inventory:add("herb", "Spirit Herb", 1)
    self.g:cultivation().paths:add(P.Healing, 3)
    self:update_quest_progress("gather_herb", 1)
    self.effects:burst({ "effect_leaf", "effect_spark" }, x, y - 6, { count = 8, speed = 22, life = 0.7 })
    self:toast("Gathered Spirit Herb (+3 Healing)", palette.path[P.Healing + 1])
  elseif kind == "train" then
    self.g:cultivation().paths:add(P.Strength, 5)
    self.effects:burst({ "effect_spark" }, x, y - 8, { count = 10, speed = 60, life = 0.4 })
    self.effects:float("+5 STR", x, y - 26, palette.path[P.Strength + 1])
    self:toast("Training pays off (+5 Strength)", palette.path[P.Strength + 1])
  elseif kind == "shrine" then
    self.hp = self.max_hp
    self.g:cultivation().paths:add(P.Wisdom, 2)
    self.effects:ring("effect_ring_gold", x, y, { life = 0.6, scale = 1.2, grow = 5 })
    self.dialogue:open("Mossy Shrine", { "You bow, and the world feels a little clearer." })
  elseif kind == "mine" then
    self.inventory:add("shard", "Jade Shard", 1)
    self.g:cultivation().paths:add(P.Refinement, 3)
    self.effects:burst({ "effect_qi" }, x, y - 8, { count = 8, speed = 25, life = 0.7 })
    self:toast("Chipped a Jade Shard (+3 Refinement)", palette.path[P.Refinement + 1])
  end
  self.g:try_interact()
end

function Play:npc_lines(npc)
  if npc.lines and #npc.lines > 0 then
    return npc.lines
  end
  local map = self:map_for_region(npc.region)
  if map then
    for _, def in ipairs(map.npcs) do
      if def.name == npc.name and def.lines then
        return def.lines
      end
    end
  end
  return NPC_DIALOGUE[npc.name] or { "..." }
end

function Play:try_use()
  if self.dialogue.active then
    self.dialogue:advance()
    return
  end
  if self.menu ~= "none" then
    return
  end
  local kind, target = self:focus()
  if kind == "npc" then
    self.dialogue:open(target.name, self:npc_lines(target))
    return
  end
  if kind == "interactable" then
    local def
    local map = self:current_map()
    for _, d in ipairs(map.interactables) do
      if d.name == target.name then def = d end
    end
    self:interact_with(def and def.kind or "lore", target.name, target.x, target.y)
  end
end



function Play:update_creatures(dt)
  local p = self:player_entity()
  if not p then return end
  for _, cr in pairs(self.creature_by_id) do
    if cr.alive and cr.region == self:region_id() then
      if cr.cooldown > 0 then
        cr.cooldown = cr.cooldown - dt
      end
      local d = math.sqrt(dist2(cr.x, cr.y, p.x, p.y))
      local tx, ty = cr.home_x, cr.home_y
      local moving = false
      if not cr.state then cr.state = "idle" end
      if d < cr.aggro then
        tx, ty = p.x, p.y
        moving = true
        cr.state = "pursuit"
      elseif dist2(cr.x, cr.y, cr.home_x, cr.home_y) > 24 * 24 then
        tx, ty = cr.home_x, cr.home_y
        moving = true
        cr.state = "patrol"
      else
        cr.state = "idle"
      end
      if moving then
        local vx, vy = tx - cr.x, ty - cr.y
        local m = math.sqrt(vx * vx + vy * vy)
        if m > 1 then
          vx, vy = vx / m, vy / m
          local step = cr.speed * dt
          local nx, ny = cr.x + vx * step, cr.y + vy * step
          if self:world():can_occupy(cr.region, nx, ny, 10, 10) then
            cr.x, cr.y = nx, ny
          end
          cr.frame_t = cr.frame_t + dt
          cr.frame = (math.floor(cr.frame_t * 8) % 2 == 0) and 0 or 1
        end
      else
        cr.frame = 0
      end
      self:world():set_entity_position(cr.id, cr.x, cr.y)
      if d < 14 and cr.cooldown <= 0 then
        cr.state = "attack"
        local dmg = self.ward > 0 and 2 or 6
        self.hp = self.hp - dmg
        self.effects:float("-" .. dmg, p.x, p.y - 26, palette.hp)
        self.effects:burst({ "effect_spark" }, p.x, p.y, { count = 5, speed = 40, life = 0.3 })
        cr.cooldown = 1.1
        if self.hp <= 0 then
          cr.state = "idle"
          self:down_player()
        end
      end
    end
  end
end

function Play:down_player()
  self.hp = self.max_hp
  local map = self:current_map()
  if map and map.spawn then
    self:place_player(self:region_name(), map:tile_center(map.spawn.tx), map:tile_center(map.spawn.ty))
  end
  self:toast("Your vision blurs... you awaken at the shrine.", palette.hp)
end



function Play:check_exits()
  if self.exit_cool > 0 then return end
  local map = self:current_map()
  if not map then return end
  local p = self:player_entity()
  if not p then return end
  for _, e in ipairs(map.exits) do
    local ex = map:tile_center(e.tx)
    local ey = map:tile_center(e.ty)
    if dist2(p.x, p.y, ex, ey) < 14 * 14 then
      local target = self:map_for_name(e.target)
      if target then
        local entry
        for _, te in ipairs(target.exits) do
          if te.target == map.name then entry = te end
        end
        local nx, ny = ex, ey
        if entry then
          nx = target:tile_center(entry.tx)
          ny = target:tile_center(entry.ty)
          local dx, dy = builder.entry_offset(entry.side)
          nx, ny = nx + dx, ny + dy
        end
        self:place_player(target.name, nx, ny)
        self.exit_cool = 0.5
        self.effects:burst({ "effect_mote" }, nx, ny, { count = 10, speed = 20, life = 0.7 })
        self:toast("Entered " .. target.name, palette.gold)
        break
      end
    end
  end
end



function Play:edge(key, r)
  if self.prev == nil then self.prev = {} end
  if key == nil or r == nil then return false end
  local now = r:is_held(key)
  if now == nil then now = false end
  local was = self.prev[key] == true
  self.prev[key] = now
  return now and not was
end

function Play:update(dt, r)
  if r == nil then
    r = self.engine and self.engine.input or nil
  end
  if r == nil then
    r = { is_held = function() return false end }
  end
  if self.prev == nil then self.prev = {} end


  local toggle_status = self:edge(Key.Tab, r)
  local toggle_inv = self:edge(Key.I, r)
  local use_space = self:edge(Key.Space, r)
  local use_enter = self:edge(Key.Enter, r)
  local use = use_space or use_enter
  local culti = self:edge(Key.C, r)
  local attack = self:edge(Key.J, r)
  local dodge = self:edge(Key.K, r)
  local ability_index = nil
  for i = 1, 6 do
    local keys = { Key.Number1, Key.Number2, Key.Number3, Key.Number4, Key.Number5, Key.Number6 }
    if self:edge(keys[i], r) then
      ability_index = i
    end
  end

  if toggle_status then
    self.menu = (self.menu == "status") and "none" or "status"
  elseif toggle_inv then
    self.menu = (self.menu == "inventory") and "none" or "inventory"
  end

  local cult = self.g:cultivation()
  local blocking = self.dialogue.active or self.menu ~= "none" or cult.act.active


  local dx, dy = 0, 0
  if not blocking and not self.dodging then
    dx, dy = self.g:read_move_dir(r)
  end
  if self.dodging then
    dx, dy = 0, 0
  end
  self.g:move_player(dx, dy, dt)
  self.g:follow_player()

  if dx ~= 0 or dy ~= 0 then
    self.moving = true
    if dx < 0 then self.dir = 1 elseif dx > 0 then self.dir = 2
    elseif dy < 0 then self.dir = 3 elseif dy > 0 then self.dir = 0 end
  else
    self.moving = false
  end

  if use then
    self:try_use()
  end
  if culti and not blocking then
    self.g:try_start_cultivation()
  end


  if false and attack and not blocking and not self.attacking then
    self.attacking = true
    self.attack_t = 0.3
    self:light_attack()
  end
  if dodge and not blocking and not self.dodging then
    self.dodging = true
    self.dodge_t = 0.25
  end
  if ability_index and not blocking then
    self:use_ability(ability_index)
  end

  local err = self.g:update(dt, nil)
  if err then
    return err
  end

  self.abilities:update(dt)
  self:update_meditation(dt)
  if self.ward > 0 then self.ward = self.ward - dt end
  if self.sense > 0 then self.sense = self.sense - dt end
  if self.reveal > 0 then self.reveal = self.reveal - dt end
  if self.exit_cool > 0 then self.exit_cool = self.exit_cool - dt end

  if self.attacking then
    self.attack_t = self.attack_t - dt
    if self.attack_t <= 0 then
      self.attacking = false
    end
  end
  if self.dodging then
    self.dodge_t = self.dodge_t - dt
    if self.dodge_t <= 0 then
      self.dodging = false
    end
  end
  self:update_creatures(dt)
  self.effects:update(dt)


  for i = #self._toasts, 1, -1 do
    local t = self._toasts[i]
    t.life = t.life - dt
    if t.life <= 0 then
      table.remove(self._toasts, i)
    end
  end


  self.anim_t = self.anim_t + dt
  if self.moving then
    self.frame = (math.floor(self.anim_t * 8) % 2 == 0) and 1 or 3
  else
    self.frame = (math.floor(self.anim_t * 2) % 2 == 0) and 0 or 2
  end

  self:check_exits()
  self:clamp_camera()
  return nil
end

function Play:draw(canvas)
  if canvas.width ~= self.view_w or canvas.height ~= self.view_h then
    self.view_w = canvas.width
    self.view_h = canvas.height
    self:clamp_camera()
  end
  self.renderer:draw(canvas, self)
  self.hud:draw(canvas, self)
end





function Play:light_attack()
  local p = self:player_entity()
  if not p then return end
  local dmg = 5 + (self.g:cultivation().paths:get(require("game.cultivation.paths").Path.Strength) / 10)
  local ox, oy = 0, 0
  if self.dir == 0 then oy = 16 elseif self.dir == 3 then oy = -16
  elseif self.dir == 1 then ox = -16 else ox = 16 end
  self.effects:burst({ "effect_spark" }, p.x + ox, p.y + oy, { count = 4, speed = 60, life = 0.3 })
  self:hit_creatures(p.x, p.y, 36, dmg)
end


function Play:add_quest(q)
  if not q then return end
  self.quests[q.id] = q
  q:accept()
  if self.active_quest == nil then
    self.active_quest = q.id
  end
end

function Play:complete_quest(id)
  local q = self.quests[id]
  if not q then return false end
  if q:is_complete() and q:claim() then
    if self.active_quest == id then
      self.active_quest = nil
    end
    return true
  end
  return false
end

function Play:update_quest_progress(key, amount)
  amount = amount or 1
  for _, q in pairs(self.quests) do
    if q.state == "active" then
      q:advance(key, amount)
    end
  end
end


function Play:on_escape()
  if self.menu ~= "none" then
    self.menu = "none"
    return true
  end
  if self.dialogue.active then
    self.dialogue:close()
    return true
  end
  return false
end

function Play:toggle_pause()
  self:pause(not self.paused)
end

function Play:pause(on)
  self.paused = on and true or false
  if on then
    self.g.state.clock:pause()
    if self.engine then self.engine.clock:pause() end
  else
    self.g.state.clock:resume()
    if self.engine then self.engine.clock:resume() end
  end
end

function Play:ability_ref()
  return self.abilities
end

function Play:save()
  local inv = {}
  for _, item in ipairs(self.inventory:list()) do
    inv[#inv + 1] = { id = item.id, name = item.name, count = item.count }
  end
  local qlist = {}
  for _, q in pairs(self.quests) do
    qlist[#qlist + 1] = {
      id = q.id,
      title = q.title,
      state = q.state,
      objectives = q.objectives,
      rewards = q.rewards,
      progress = q.progress,
    }
  end
  return json.encode({
    version = 1,
    game = self.g:save(),
    hp = self.hp,
    max_hp = self.max_hp,
    stamina = self.stamina,
    max_stamina = self.max_stamina,
    inventory = inv,
    quests = qlist,
    active_quest = self.active_quest,
    equipment = { slots = self.equipment.slots, effects = self.equipment.effects },
  })
end

function Play:load(data)
  local decoded, derr = json.decode(data)
  if not decoded or type(decoded) ~= "table" or decoded.game == nil then
    return derr or "save: invalid payload"
  end
  if decoded.hp then
    if type(decoded.hp) ~= "number" or decoded.hp < 0 or decoded.hp ~= decoded.hp then
      decoded.hp = 100
    end
  end
  if decoded.max_hp then
    if type(decoded.max_hp) ~= "number" or decoded.max_hp < 1 or decoded.max_hp ~= decoded.max_hp then
      decoded.max_hp = 100
    end
  end
  if decoded.hp and decoded.max_hp and decoded.hp > decoded.max_hp then
    decoded.hp = decoded.max_hp
  end
  local err = self.g:load(decoded.game)
  if err then
    return err
  end
  self.g.demo_seeded = false
  self:reconcile_world()
  self.hp = decoded.hp or self.max_hp
  self.max_hp = decoded.max_hp or self.max_hp
  self.stamina = decoded.stamina or self.max_stamina or 100
  self.max_stamina = decoded.max_stamina or self.max_stamina or 100
  self.inventory = inventory.new()
  for _, item in ipairs(decoded.inventory or {}) do
    self.inventory:add(item.id, item.name, item.count)
  end
  self.dialogue:close()
  self.effects:clear()
  self._toasts = {}
  self._rank = self.g:cultivation().rank
  self.meditating = false
  self.quests = {}
  if decoded.quests then
    for _, qd in ipairs(decoded.quests) do
      local q = quest.new(qd.id, qd.title, qd.objectives, qd.rewards)
      q:__deserialize(qd)
      self.quests[qd.id] = q
    end
  end
  self.active_quest = decoded.active_quest or nil
  self.equipment = equipment.new()
  if decoded.equipment then
    self.equipment:__deserialize(decoded.equipment)
  end
  self:toast("Progress restored.", palette.gold)
  return nil
end

function Play:shutdown()
  self.g:shutdown()
end

return M