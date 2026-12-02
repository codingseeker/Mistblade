



local canvas = require("engine.render.canvas")

local M = {}

local function c(r, g, b, a)
  return canvas.color(r, g, b, a)
end

M.ink = c(26, 29, 34, 255)
M.ink_soft = c(44, 44, 52, 255)
M.parchment = c(232, 220, 192, 255)
M.parchment_dark = c(196, 180, 146, 255)
M.parchment_deep = c(120, 104, 78, 255)
M.panel = c(28, 26, 34, 235)
M.panel_edge = c(224, 184, 96, 255)
M.gold = c(224, 184, 96, 255)
M.jade = c(79, 208, 160, 255)
M.jade_soft = c(143, 240, 200, 255)
M.jade_deep = c(42, 154, 112, 255)
M.qi = c(120, 220, 255, 255)
M.qi_dark = c(40, 90, 130, 255)
M.hp = c(226, 92, 92, 255)
M.hp_dark = c(120, 40, 40, 255)
M.xp = c(255, 200, 80, 255)
M.white = c(245, 245, 240, 255)
M.shadow = c(0, 0, 0, 110)
M.water = c(58, 110, 165, 255)
M.spirit = c(180, 200, 255, 255)

M.path = {
  c(255, 100, 100, 255),
  c(110, 180, 255, 255),
  c(220, 130, 255, 255),
  c(255, 170, 110, 255),
  c(180, 140, 255, 255),
  c(120, 255, 200, 255),
}

return M