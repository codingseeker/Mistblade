local camera = require("engine.camera")
local input = require("engine.input")
local render = require("engine.render.canvas")
local serial = require("engine.serial")
local cultivation = require("game.cultivation.cultivation")
local c_events = require("game.cultivation.events")
local paths = require("game.cultivation.paths")
local motion = require("game.motion")
local player = require("game.player")
local state = require("game.state")
local world = require("game.world.world")

local M = {}

M.MoveSpeed = 80.0

local playerSize = 1.0
local tickLogInterval = 120

local probeX = 64.0
local probeY = 48.0
local probeBase = 8.0
local probeAmp = 8.0
local probePeriod = 24.0
local originBox = 32.0
local markerSize = 10.0
local demoMoveA = 15
local demoMoveB = 30

local cultiCooldownTicks = 40
local panelTopX = 1130.0
local panelTopY = 640.0
local panelW = 130.0
local panelH = 64.0
local barH = 4.0
local gap = 4.0

local bgColor = render.color(16, 24, 32, 255)
local worldColor = render.color(96, 196, 96, 255)
local debugColor = render.color(220, 80, 80, 255)
local originColor = render.color(230, 200, 80, 255)
local entityColor = render.color(80, 150, 220, 255)
local obstacleColor = render.color(105, 105, 115, 255)
local interactableColor = render.color(150, 90, 210, 255)

local qigColor = render.color(100, 220, 255, 255)
local capColor = render.color(255, 200, 80, 255)
local timeColor = render.color(140, 255, 130, 255)
local panelBg = render.color(20, 20, 28, 255)
local pathColorStreng = render.color(255, 90, 90, 255)
local pathColorDefn = render.color(100, 180, 255, 255)
local pathColorWis = render.color(230, 120, 255, 255)
local pathColorRefn = render.color(255, 160, 100, 255)
local pathColorHeal = render.color(160, 120, 255, 255)
local pathColorInfo = render.color(120, 255, 200, 255)

local Game = {}
Game.__index = Game

function M.new()
  local w = world.new()
  local r = w:create_region("The Jade Shore")
  local id = w:create_entity(r.id, 16, 16)
  local p = player.new(id, "Cultivator")
  local g = setmetatable({
    log = nil,
    state = state.new(w, p),
    camera = camera.new(0, 0, 1.25),
    spawn_region = r.id,
    demo_seeded = false,
    demo_entity = nil,
    demo_region_a = nil,
    demo_region_b = nil,
    demo_region_c = nil,
    interact_space_armed = false,
    interact_enter_armed = false,
    player = nil,
    player_events = nil,
    prev_rank = nil,
    prev_paths = nil,
    culti_armed = false,
    culti_cooldown = 0,
  }, Game)
  g.player = g.state.player
  g.player_events = w:entity_events()
  g.prev_rank = g.player.cult.rank
  g.prev_paths = paths.set_from_table(g.player.cult.paths)
  g.player_events:subscribe(function(e) g:handle_player_event(e) end)
  return g
end

function Game:rebind()
  self.player = self.state.player
  self.player_events = self.state.world:entity_events()
  self.player_events:subscribe(function(e) self:handle_player_event(e) end)
  self.prev_rank = self.player.cult.rank
  self.prev_paths = paths.set_from_table(self.player.cult.paths)
end

function Game:handle_player_event(e)
  if self.log == nil then
    return
  end
  if e.kind == "CultivationProgressed" then
    self.log:info("player cultivation progressed", "rank", e.rank, "time", e.time, "cap", e.cap)
  elseif e.kind == "RankChanged" then
    self.log:info("player rank changed", "from", e.from, "to", e.to, "gated", e.gated)
  elseif e.kind == "PathDeveloped" then
    self.log:info("player path developed", "path", paths.name(e.path), "amount", e.amount, "value", e.value)
  elseif e.kind == "Breakthrough" then
    self.log:info("player breakthrough", "rank", e.rank)
  elseif e.kind == "ActionBlocked" then
    self.log:info("player action blocked", "reason", e.reason)
  elseif e.kind == "ActionExhausted" then
    self.log:info("player action exhausted", "gain", e.gain)
  end
end

function Game:sync_player_events()
  local c = self.player:cultivation()
  if c.rank ~= self.prev_rank then
    self.player_events:emit(c_events.rank_changed(
      self.prev_rank,
      c.rank,
      c.rank >= cultivation.MaxRank - 1 and not c.sky.entered
    ))
    self.prev_rank = c.rank
  end
  for _, p in ipairs(paths.AllPaths) do
    local v = c.paths:get(p)
    if v ~= self.prev_paths:get(p) then
      self.player_events:emit(c_events.path_developed(p, v - self.prev_paths:get(p), v))
      self.prev_paths:set(p, v)
    end
  end
end

function Game:culti_triggered(r)
  if r == nil then
    return false
  end
  local c = r:is_held(input.Key.C)
  if c and not self.culti_armed then
    self.culti_armed = true
    return true
  end
  if not c then
    self.culti_armed = false
  end
  return false
end

function Game:update_cultivation_action()
  if not self.player.alive then
    return
  end
  local c = self:cultivation()
  if not c.act.active then
    return
  end
  local _, step_err = c:action_step()
  if step_err then
    if step_err == cultivation.ErrCapReached then
      return
    end
    if step_err == cultivation.ErrQiExhausted then
      c:action_complete()
      self.player_events:emit(c_events.action_exhausted(c.act.gain))
      return
    end
  end
  self.player_events:emit(c_events.cultivation_progressed(c.rank, c.time, c.qi, c.cap))
  local _, rank, err = c:action_complete()
  if err then
    if err == cultivation.ErrTimeLocked then
      self.player_events:emit(c_events.action_blocked(cultivation.ErrTimeLocked))
    end
    return
  end
  self.player_events:emit(c_events.breakthrough(rank))
  self.culti_cooldown = cultiCooldownTicks
end

function Game:try_start_cultivation()
  if not self.player.alive then
    return
  end
  local c = self:cultivation()
  if c.act.active then
    return
  end
  local err = c:start_action()
  if err then
    self.player_events:emit(c_events.action_blocked(err))
  end
end

function Game:develop_path(p, amount)
  local gained, err = self.player:cultivation():develop_path(p, amount)
  if err then
    return 0, err
  end
  return gained, nil
end

function Game:cultivate()
  local amount, changed, err = self:cultivation():breathe()
  if changed and amount > 0 then
    local c = self:cultivation()
    self.player_events:emit(c_events.cultivation_progressed(c.rank, c.time, c.qi, c.cap))
  end
  return amount, err
end

function Game:cultivation()
  return self.player:cultivation()
end

function Game:init(e)
  self.log = e.log
  self.log:info("game initialized", "ticks_per_second", e.config.ticks_per_second)
  local c = self.player:cultivation()
  self.log:info(
    "cultivation state initialized",
    "rank", c.rank,
    "qi", c.qi,
    "capacity", c.cap,
    "path_strength", c.paths.strength,
    "path_defence", c.paths.defence,
    "path_wisdom", c.paths.wisdom,
    "path_refinement", c.paths.refinement,
    "path_healing", c.paths.healing,
    "path_information", c.paths.information
  )
  if not self.demo_seeded then
    self:seed_demo_world()
  end
  return nil
end

function Game:seed_demo_world()
  local w = self:world()
  local home = w:region(self.spawn_region)
  if not home then
    return
  end
  local b = w:create_region("The Quiet Garden")
  local c = w:create_region("The Jade Hollow")
  w:connect_regions(home.id, b.id)
  self.demo_region_a = home.id
  self.demo_region_b = b.id
  self.demo_region_c = c.id
  w:entity_events():subscribe(function(e) self:handle_world_event(e) end)
  local re = w:create_entity(home.id, 120, 40)
  if re then
    self.demo_entity = re
  end
  w:create_obstacle(home.id, 26, 12, 4, 8)
  w:create_interactable(home.id, "jade tablet", 20, 16, 3)
  self.demo_seeded = true
end

function Game:handle_world_event(e)
  if self.log == nil then
    return
  end
  if e.kind == world.EntityCreated then
    self.log:info("world event: entity created", "entity", e.id, "region", e.region, "x", e.x, "y", e.y)
  elseif e.kind == world.EntityDestroyed then
    self.log:info("world event: entity destroyed", "entity", e.id, "region", e.region)
  elseif e.kind == world.RegionTransitioned then
    self.log:info("world event: region transition", "entity", e.entity, "from", e.from, "to", e.to)
  elseif e.kind == world.Interacted then
    self.log:info("world event: interaction", "entity", e.entity, "target", e.interactable, "region", e.region, "x", e.x, "y", e.y)
  end
end

function Game:read_move_dir(r)
  local dx, dy = 0, 0
  if r:is_held(input.Key.Left) or r:is_held(input.Key.A) then
    dx = dx - 1
  end
  if r:is_held(input.Key.Right) or r:is_held(input.Key.D) then
    dx = dx + 1
  end
  if r:is_held(input.Key.Up) or r:is_held(input.Key.W) then
    dy = dy - 1
  end
  if r:is_held(input.Key.Down) or r:is_held(input.Key.S) then
    dy = dy + 1
  end
  return dx, dy
end

function Game:move_player(dx, dy, dt)
  local p = self:world():entity(self.player.id)
  if not p then
    return
  end
  local pl = self.player
  if pl and pl.alive and pl.is_movable and not pl:is_movable() then
    return
  end
  local dxm, dym = motion.delta(M.MoveSpeed, dt, dx, dy)
  local nx, ny = p.x + dxm, p.y + dym
  if self:world():can_occupy(p.region, nx, ny, playerSize, playerSize) then
    self:world():set_entity_position(p.id, nx, ny)
  end
end

function Game:follow_player()
  local p = self:world():entity(self.player.id)
  if not p then
    return
  end
  self.camera:set_position(p.x, p.y)
end

function Game:interaction_triggered(r)
  if r == nil then
    return false
  end
  local space = r:is_held(input.Key.Space)
  local enter = r:is_held(input.Key.Enter)
  local triggered = (space and not self.interact_space_armed) or (enter and not self.interact_enter_armed)
  self.interact_space_armed = space
  self.interact_enter_armed = enter
  return triggered
end

function Game:try_interact()
  local w = self:world()
  local p = w:entity(self.player.id)
  if not p then
    return
  end
  local it, _, ok = w:nearest_interactable(p.region, p.x, p.y)
  if not ok then
    if self.log then
      self.log:info("interaction: nothing in range")
    end
    return
  end
  local err = w:interact(self.player.id, it.id)
  if err then
    if self.log then
      self.log:error("interaction failed", "err", err)
    end
    return
  end
  if self.log then
    self.log:info("interaction performed", "target", it.name)
  end
end

function Game:run_demo_transitions()
  if not self.demo_seeded or self.log == nil then
    return
  end
  local ticks = self.state.clock.ticks
  if ticks == demoMoveA then
    self.log:info("demo: transitioning A -> B", "tick", ticks)
    local err = self:world():move_entity(self.demo_entity, self.demo_region_b)
    if err then
      self.log:error("demo: transition rejected", "err", err)
    else
      self.log:info("demo: transition applied")
    end
  elseif ticks == demoMoveB then
    self.log:info("demo: transitioning B -> C", "tick", ticks)
    local err = self:world():move_entity(self.demo_entity, self.demo_region_c)
    if err then
      self.log:error("demo: transition rejected", "err", err)
    else
      self.log:info("demo: transition applied")
    end
  end
end

function Game:update(dt, r)
  if self.state.clock.paused then
    return nil
  end
  self.state.clock:step()
  local err = self:world():update(dt)
  if err then
    return err
  end
  self:sync_player_events()
  if self.player.alive then
    local dx, dy = 0, 0
    if r ~= nil then
      dx, dy = self:read_move_dir(r)
    end
    self:move_player(dx, dy, dt)
    self:follow_player()
  end
  if self.player.alive and self:interaction_triggered(r) then
    self:try_interact()
  end
  if self.player.alive and self:culti_triggered(r) then
    self:try_start_cultivation()
  end
  if self.culti_cooldown > 0 then
    self.culti_cooldown = self.culti_cooldown - 1
  end
  self:update_cultivation_action()
  self:run_demo_transitions()
  if self.state.clock.ticks % tickLogInterval == 0 and self.log ~= nil then
    self.log:info("simulation tick", "tick", self.state.clock.ticks, "dt", dt)
  end
  return nil
end

function Game:draw_background(canvas)
  canvas:fill(bgColor)
end

function Game:draw_world(canvas)
  local view = camera.viewport(canvas.width, canvas.height)
  local half = (probeBase + probeAmp * math.sin(self:ticks() / probePeriod)) * self.camera.zoom
  local cx, cy = self.camera:world_to_screen(probeX, probeY, view)
  canvas:fill_rect(cx - half, cy - half, half * 2, half * 2, worldColor)

  for _, o in pairs(self:world().obstacles) do
    local x, y = self.camera:world_to_screen(o.x, o.y, view)
    canvas:fill_rect(x, y, o.w * self.camera.zoom, o.h * self.camera.zoom, obstacleColor)
  end
end

function Game:draw_culti_debug(canvas)
  local d = self:cultivation():debug_capture()
  canvas:fill_rect(panelTopX, panelTopY, panelW, panelH, panelBg)
  local rankW = d.rank / cultivation.MaxRank * (panelW - 8)
  canvas:fill_rect(panelTopX + 4, panelTopY + 4, rankW, barH, originColor)
  local qiW = (d.qi / d.qi_max) * (panelW - 8)
  canvas:fill_rect(panelTopX + 4, panelTopY + 4 + barH + gap, qiW, barH, qigColor)
  local capW = (d.cap / d.qi_max) * (panelW - 8)
  canvas:fill_rect(panelTopX + 4, panelTopY + 4 + 2 * (barH + gap), capW, barH, capColor)
  local progressW = d.progress * (panelW - 8)
  canvas:fill_rect(panelTopX + 4, panelTopY + 4 + 3 * (barH + gap), progressW, barH, timeColor)
  local pathColors = { pathColorStreng, pathColorDefn, pathColorWis, pathColorRefn, pathColorHeal, pathColorInfo }
  local pathVals = {
    d.paths.strength,
    d.paths.defence,
    d.paths.wisdom,
    d.paths.refinement,
    d.paths.healing,
    d.paths.information,
  }
  for i = 1, 6 do
    local pW = pathVals[i] / 500.0 * (panelW - 8)
    if pW > panelW - 8 then
      pW = panelW - 8
    end
    local y = panelTopY + 4 + 4 * (barH + gap) + (i - 1) * (2 + gap)
    canvas:fill_rect(panelTopX + 4, y, pW, 2, pathColors[i])
  end
end

function Game:draw_debug(canvas)
  local view = camera.viewport(canvas.width, canvas.height)
  canvas:stroke_rect(0, 0, view.Width, view.Height, debugColor)
  canvas:fill_rect(view.Width / 2 - 1, view.Height / 2 - 20, 2, 40, debugColor)
  canvas:fill_rect(view.Width / 2 - 20, view.Height / 2 - 1, 40, 2, debugColor)
  local x, y = self.camera:world_to_screen(0, 0, view)
  local ox, oy = self.camera:world_to_screen(originBox, originBox, view)
  canvas:stroke_rect(x, y, ox - x, oy - y, originColor)
  self:draw_culti_debug(canvas)
end

function Game:draw_actors(canvas)
  local view = camera.viewport(canvas.width, canvas.height)
  for _, it in pairs(self:world().interactables) do
    local sx, sy = self.camera:world_to_screen(it.x, it.y, view)
    local cr = it.radius * self.camera.zoom
    canvas:stroke_rect(sx - cr, sy - cr, cr * 2, cr * 2, interactableColor)
    canvas:fill_rect(sx - 3, sy - 3, 6, 6, interactableColor)
  end
  for _, e in pairs(self:world().entities) do
    local sx, sy = self.camera:world_to_screen(e.x, e.y, view)
    canvas:fill_rect(sx - markerSize / 2, sy - markerSize / 2, markerSize, markerSize, entityColor)
  end
end

function Game:draw(canvas)
  self:draw_background(canvas)
  self:draw_world(canvas)
  self:draw_debug(canvas)
  self:draw_actors(canvas)
end

function Game:camera_ref()
  return self.camera
end

function Game:world()
  return self.state.world
end

function Game:player_ref()
  return self.state.player
end

function Game:ticks()
  return self.state.clock.ticks
end

function Game:pause()
  self.state.clock:pause()
end

function Game:resume()
  self.state.clock:resume()
end

function Game:snapshot()
  local data = serial.marshal(self.state)
  local s = state.new()
  serial.unmarshal(data, s)
  return s
end

function Game:restore(s)
  self.state = s
  self:rebind()
end

function Game:save()
  return serial.marshal(self.state)
end

function Game:load(data)
  local s = state.new()
  local _, err = serial.unmarshal(data, s)
  if err then
    return err
  end
  self.state = s
  self:rebind()
  return nil
end

function Game:shutdown()
  if self.log then
    self.log:info("game shutdown complete", "ticks", self.state.clock.ticks)
  end
end

return M