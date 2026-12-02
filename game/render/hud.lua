

local palette = require("game.render.palette")
local paths = require("game.cultivation.paths")
local capability = require("game.cultivation.capability")
local touch_controls = require("engine.platform.love.touch")

local M = {}

local Hud = {}
Hud.__index = Hud

function M.new(assets)
  return setmetatable({ assets = assets }, Hud)
end

local function txt(canvas, s, x, y, scale, color)
  if canvas.print then
    canvas:print(s, x, y, scale or 1, color or palette.white)
  end
end

function Hud:panel(canvas, x, y, w, h)
  canvas:fill_rect(x, y, w, h, palette.panel)
  canvas:stroke_rect(x, y, w, h, palette.panel_edge)
end

function Hud:bar(canvas, x, y, w, h, ratio, fill, back)
  if ratio < 0 then ratio = 0 end
  if ratio > 1 then ratio = 1 end
  canvas:fill_rect(x, y, w, h, back or palette.qi_dark)
  canvas:fill_rect(x, y, math.floor(w * ratio), h, fill)
  canvas:stroke_rect(x, y, w, h, palette.ink)
end

function Hud:draw_vitals(canvas, play)
  local cult = play.game:cultivation()
  self:panel(canvas, 8, 8, 208, 60)
  txt(canvas, play:player_name() .. "  Rank " .. cult.rank, 16, 12, 1, palette.parchment)
  txt(canvas, "HP", 16, 28, 1, palette.hp)
  self:bar(canvas, 40, 29, 168, 8, play.hp / play.max_hp, palette.hp)
  txt(canvas, "Qi", 16, 42, 1, palette.qi)
  self:bar(canvas, 40, 43, 168, 8, cult.qi / 1000, palette.qi)
  txt(canvas, "St", 16, 56, 1, palette.xp)
  self:bar(canvas, 40, 57, 168, 6, play.stamina / play.max_stamina, palette.xp)
  local progress = cult:rank_progress()
  txt(canvas, "Dao", 16 + 88, 56, 1, palette.gold)
  self:bar(canvas, 40 + 88, 57, 80, 6, progress, palette.gold)
end

function Hud:draw_ability_bar(canvas, play)
  local ab = play:ability_ref()
  local defs = ab:defs()
  local slot = 34
  local gap = 6
  local total = #defs * slot + (#defs - 1) * gap
  local x = math.floor((canvas.width - total) / 2)
  local y = canvas.height - slot - 10
  for i, def in ipairs(defs) do
    local sx = x + (i - 1) * (slot + gap)
    local unlocked = ab:unlocked(def)
    local color = palette.path[def.path + 1]
    if not unlocked then
      color = palette.ink_soft
    end
    canvas:fill_rect(sx, y, slot, slot, palette.panel)
    canvas:fill_rect(sx + 3, y + 3, slot - 6, slot - 6, color)
    canvas:stroke_rect(sx, y, slot, slot, palette.panel_edge)
    local ratio = ab:ratio(def)
    if ratio > 0 then
      canvas:fill_rect(sx + 3, y + 3, slot - 6, math.floor((slot - 6) * ratio), palette.ink)
    end
    txt(canvas, tostring(i), sx + 4, y + 2, 1, palette.ink)
    txt(canvas, def.name, sx + 1, y + slot + 2, 1, palette.parchment_dark)
  end
end

function Hud:draw_prompt(canvas, prompt)
  if not prompt then
    return
  end
  local w = 20 + #prompt * 7
  local x = math.floor((canvas.width - w) / 2)
  local y = canvas.height - 96
  self:panel(canvas, x, y, w, 24)
  txt(canvas, prompt, x + 10, y + 7, 1, palette.white)
end

function Hud:draw_dialogue(canvas, dialogue)
  local line = dialogue:current()
  if not line then
    return
  end
  local w = canvas.width - 80
  local x = 40
  local y = canvas.height - 150
  self:panel(canvas, x, y, w, 78)
  if dialogue.speaker then
    txt(canvas, dialogue.speaker, x + 14, y + 8, 1, palette.gold)
  end
  txt(canvas, line, x + 14, y + 30, 1, palette.parchment)
  txt(canvas, "Space", x + w - 50, y + 60, 1, palette.parchment_dark)
end

function Hud:draw_status(canvas, play)
  local cult = play.game:cultivation()
  local w, h = 420, 300
  local x = math.floor((canvas.width - w) / 2)
  local y = math.floor((canvas.height - h) / 2)
  self:panel(canvas, x, y, w, h)
  txt(canvas, "Cultivation", x + 18, y + 14, 2, palette.gold)
  txt(canvas, "Rank " .. cult.rank .. "   Qi " .. math.floor(cult.qi), x + 18, y + 44, 1, palette.white)
  for i, path in ipairs(paths.AllPaths) do
    local value = cult.paths:get(path)
    local level = cult:capability_level(path)
    local ly = y + 74 + (i - 1) * 34
    txt(canvas, paths.name(path), x + 18, ly, 1, palette.path[path + 1])
    txt(canvas, capability.level_name(level) .. "  (" .. value .. ")", x + 150, ly, 1, palette.parchment)
    self:bar(canvas, x + 18, ly + 14, w - 36, 8, value / 500, palette.path[path + 1])
  end
  txt(canvas, "Tab to close", x + w - 110, y + h - 22, 1, palette.parchment_dark)
end

function Hud:draw_inventory(canvas, play)
  local inv = play.inventory
  local w, h = 420, 300
  local x = math.floor((canvas.width - w) / 2)
  local y = math.floor((canvas.height - h) / 2)
  self:panel(canvas, x, y, w, h)
  txt(canvas, "Inventory", x + 18, y + 14, 2, palette.gold)
  local items = inv:list()
  if #items == 0 then
    txt(canvas, "(empty)", x + 18, y + 50, 1, palette.parchment_dark)
  end
  for i, item in ipairs(items) do
    local ly = y + 50 + (i - 1) * 34
    canvas:fill_rect(x + 18, ly, 24, 24, palette.parchment_deep)
    canvas:stroke_rect(x + 18, ly, 24, 24, palette.ink)
    txt(canvas, item.name, x + 54, ly + 2, 1, palette.white)
    txt(canvas, "x" .. item.count, x + w - 60, ly + 2, 1, palette.gold)
  end
  txt(canvas, "I to close", x + w - 100, y + h - 22, 1, palette.parchment_dark)
end

function Hud:draw_toast(canvas, play)
  local msgs = play:toasts()
  local y = 80
  for _, m in ipairs(msgs) do
    local w = 16 + #m.text * 7
    local x = math.floor((canvas.width - w) / 2)
    canvas:fill_rect(x, y, w, 22, palette.panel)
    canvas:stroke_rect(x, y, w, 22, m.color or palette.panel_edge)
    txt(canvas, m.text, x + 8, y + 6, 1, m.color or palette.parchment)
    y = y + 26
  end
end

function Hud:draw_pause(canvas)
  canvas:fill_rect(0, 0, canvas.width, canvas.height, palette.shadow)
  txt(canvas, "Paused", math.floor(canvas.width / 2) - 24, math.floor(canvas.height / 2) - 8, 2, palette.gold)
end

function Hud:draw_region(canvas, play)
  local name = play:region_name()
  if name then
    txt(canvas, name, 12, canvas.height - 24, 1, palette.parchment_dark)
  end
end

function Hud:touch_box(canvas, r, fill, edge, label)
  canvas:fill_rect(r.x, r.y, r.w, r.h, fill)
  canvas:stroke_rect(r.x, r.y, r.w, r.h, edge)
  if label then
    local tw = canvas:measure(label)
    txt(canvas, label, r.x + (r.w - tw) / 2, r.y + (r.h - 12) / 2, 1, palette.parchment)
  end
end

function Hud:draw_touch_controls(canvas, touch)
  local zones = touch.zones
  if not zones or not zones.width or zones.width == 0 then
    return
  end
  local held = touch:held()
  local fill = palette.ink_soft
  local edge = palette.parchment_deep
  for _, dir in ipairs({ "up", "down", "left", "right" }) do
    local r = zones.pad[dir]
    self:touch_box(canvas, r, fill, held[dir] and palette.panel_edge or edge)
  end
  for i, def in ipairs(touch_controls.BUTTONS) do
    local r = zones.buttons[i]
    self:touch_box(canvas, r, held[i] and palette.jade_deep or fill,
      held[i] and palette.jade_soft or edge, def.label)
  end
  self:touch_box(canvas, zones.menu, fill,
    held.menu and palette.panel_edge or edge, touch_controls.MENU.label)
end

function Hud:draw(canvas, play)
  self:draw_vitals(canvas, play)
  self:draw_region(canvas, play)
  if not play.dialogue.active and play.menu == "none" then
    self:draw_prompt(canvas, play:prompt())
    self:draw_ability_bar(canvas, play)
  end
  if play.dialogue.active then
    self:draw_dialogue(canvas, play.dialogue)
  end
  if play.menu == "status" then
    self:draw_status(canvas, play)
  elseif play.menu == "inventory" then
    self:draw_inventory(canvas, play)
  end
  self:draw_toast(canvas, play)
  if play.touch and play.touch.visible then
    self:draw_touch_controls(canvas, play.touch)
  end
  if play.game.state.clock.paused then
    self:draw_pause(canvas)
  end
end

return M