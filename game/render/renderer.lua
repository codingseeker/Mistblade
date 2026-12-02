

local palette = require("game.render.palette")

local M = {}

local TILE = 16

local function by_depth(a, b)
  return a.y < b.y
end

local Renderer = {}
Renderer.__index = Renderer

function M.new(assets)
  return setmetatable({ assets = assets, list = {}, count = 0 }, Renderer)
end

function Renderer:push(y, draw)
  local list = self.list
  local n = self.count + 1
  list[n] = { y = y, draw = draw }
  self.count = n
end

function Renderer:clear_list()
  local list = self.list
  for i = 1, self.count do
    list[i] = nil
  end
  self.count = 0
end

local function sheet_for_npc(role)
  if role == "elder" then
    return "char_elder"
  end
  if role == "cultivator" then
    return "char_cultivator"
  end
  return "char_villager"
end

local function sheet_for_creature(role)
  if role == "spirit" then
    return "creature_spirit"
  end
  return "creature_beast"
end

function Renderer:shadow(canvas, camera, view, x, y)
  local sx, sy = camera:world_to_screen(x, y, view)
  canvas:fill_rect(math.floor(sx - 7 * camera.zoom), math.floor(sy - 2 * camera.zoom),
    14 * camera.zoom, 4 * camera.zoom, palette.shadow)
end

function Renderer:draw_tiles(canvas, play, map, camera, view)
  local zoom = camera.zoom
  local wl, wt = camera:screen_to_world(0, 0, view)
  local wr, wb = camera:screen_to_world(view.Width, view.Height, view)
  local x0 = math.max(1, math.floor(wl / TILE) + 1)
  local y0 = math.max(1, math.floor(wt / TILE) + 1)
  local x1 = math.min(map.w, math.floor(wr / TILE) + 2)
  local y1 = math.min(map.h, math.floor(wb / TILE) + 2)
  local screen_x = math.floor((x0 - 1) * TILE * zoom - (camera.x * zoom - view.Width / 2))
  for ty = y0, y1 do
    local sy = math.floor((ty - 1) * TILE * zoom - (camera.y * zoom - view.Height / 2))
    for tx = x0, x1 do
      self.assets:draw_tile(canvas, map:get(tx, ty), screen_x, sy, zoom)
      screen_x = screen_x + TILE * zoom
    end
  end
end

function Renderer:visible(map, camera, view, x, y, w, h)
  local sx, sy = camera:world_to_screen(x, y, view)
  local sw, sh = w * camera.zoom, h * camera.zoom
  return sx + sw >= 0 and sy + sh >= -camera.zoom * 2
    and sx <= view.Width and sy <= view.Height
end

function Renderer:actor(canvas, camera, view, sheet, x, y, dir, frame, flip)
  local zoom = camera.zoom
  local sx, sy = camera:world_to_screen(x, y, view)
  self:shadow(canvas, camera, view, x, y)
  local dw = 16 * zoom
  local dh = 24 * zoom
  self.assets:draw_char(canvas, sheet, dir, frame,
    math.floor(sx - dw / 2), math.floor(sy - dh + 3 * zoom), zoom, flip)
end

function Renderer:creature(canvas, camera, view, sheet, x, y, frame)
  local zoom = camera.zoom
  local sx, sy = camera:world_to_screen(x, y, view)
  self:shadow(canvas, camera, view, x, y)
  local a = self.assets:get(sheet)
  if not a then
    return
  end
  local dw = 24 * zoom
  local dh = 20 * zoom
  canvas:draw_image(math.floor(sx - dw / 2), math.floor(sy - dh + 3 * zoom), a,
    frame * 24, 0, 24, 20, zoom, false, 255)
end

function Renderer:draw(canvas, play)
  local game = play.game
  local camera = game:camera_ref()
  local view = { Width = canvas.width, Height = canvas.height }
  local map = play:current_map()
  if not map then
    canvas:fill(palette.ink)
    return
  end

  canvas:fill(play:region_sky_color(map))

  self:draw_tiles(canvas, play, map, camera, view)
  self:clear_list()

  local assets = self.assets
  local zoom = camera.zoom
  for _, d in ipairs(map.decor) do
    if self:visible(map, camera, view, d.x, d.y, d.w, d.h) then
      local asset_id = "prop_" .. d.name
      local sx, sy = camera:world_to_screen(d.x, d.y, view)
      self:push(d.y + d.h, function()
        assets:draw(canvas, asset_id, math.floor(sx), math.floor(sy), { scale = zoom })
      end)
    end
  end

  for _, npc in ipairs(play:npcs()) do
    if self:visible(map, camera, view, npc.x - 12, npc.y - 28, 24, 30) then
      local sheet = sheet_for_npc(npc.role)
      local nx, ny, dir, frame, flip = npc.x, npc.y, npc.dir, npc.frame, npc.flip
      self:push(ny, function()
        self:actor(canvas, camera, view, sheet, nx, ny, dir, frame, flip)
      end)
    end
  end

  for _, cr in ipairs(play:creatures()) do
    if cr.alive and self:visible(map, camera, view, cr.x - 12, cr.y - 24, 24, 26) then
      local sheet = sheet_for_creature(cr.role)
      local cx, cy, frame = cr.x, cr.y, cr.frame
      self:push(cy, function()
        self:creature(canvas, camera, view, sheet, cx, cy, frame)
      end)
    end
  end

  local p = play:player_view()
  local px, py, dir, frame, flip = p.x, p.y, p.dir, p.frame, p.flip
  self:push(py, function()
    self:actor(canvas, camera, view, "char_player", px, py, dir, frame, flip)
  end)

  local list = self.list
  table.sort(list, by_depth)
  for i = 1, self.count do
    list[i].draw()
  end
  self:clear_list()

  play.effects:draw(canvas, self.assets, camera, view)
end

return M