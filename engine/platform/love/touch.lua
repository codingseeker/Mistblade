local input = require("engine.input")

local M = {}

local Key = input.Key

M.PAD = { up = Key.Up, down = Key.Down, left = Key.Left, right = Key.Right }

M.BUTTONS = {
  { key = Key.Space, label = "A" },
  { key = Key.Number1, label = "B" },
  { key = Key.C, label = "C" },
  { key = Key.K, label = "D" },
}

M.MENU = { key = Key.Escape, label = "=" }

local DIRECTIONS = { "up", "down", "left", "right" }

local Touch = {}
Touch.__index = Touch

local function scale_for(width, height)
  local side = math.min(width, height)
  local cell = math.floor(side * 0.16)
  if cell < 44 then
    cell = 44
  end
  if cell > 96 then
    cell = 96
  end
  local button = math.floor(cell * 0.44)
  if button < 26 then
    button = 26
  end
  return cell, button
end

local function rect(x, y, w, h)
  return { x = x, y = y, w = w, h = h }
end

function M.new(state, opts)
  opts = opts or {}
  return setmetatable({
    input = state,
    touches = {},
    visible = opts.visible == true,
    zones = { pad = {}, buttons = {}, menu = nil, width = 0, height = 0 },
  }, Touch)
end

function Touch:show()
  self.visible = true
end

function Touch:reset()
  self.touches = {}
  self:apply()
end

function Touch:layout(width, height)
  width = tonumber(width) or 0
  height = tonumber(height) or 0
  local cell, button = scale_for(width, height)
  local margin = math.floor(cell * 0.4)
  local pad_x = margin
  local pad_y = height - margin - cell * 3
  local pad = {}
  for i, dir in ipairs(DIRECTIONS) do
    local col, row
    if dir == "up" then
      col, row = 2, 1
    elseif dir == "down" then
      col, row = 2, 3
    elseif dir == "left" then
      col, row = 1, 2
    else
      col, row = 3, 2
    end
    pad[dir] = rect(pad_x + (col - 1) * cell, pad_y + (row - 1) * cell, cell, cell)
  end
  local buttons = {}
  local bx = width - margin - button * 2 - math.floor(button * 0.25)
  local by = height - margin - button * 2 - math.floor(button * 0.25)
  for i = 1, #M.BUTTONS do
    local col = (i - 1) % 2
    local row = math.floor((i - 1) / 2)
    buttons[i] = rect(bx + col * (button + math.floor(button * 0.25)),
      by + row * (button + math.floor(button * 0.25)), button, button)
  end
  local menu = rect(width - margin - button * 2, margin, button * 2, button)
  self.zones = {
    pad = pad,
    buttons = buttons,
    menu = menu,
    width = width,
    height = height,
    cell = cell,
    button = button,
  }
  return self.zones
end

local function inside(r, x, y)
  return x >= r.x and y >= r.y and x < r.x + r.w and y < r.y + r.h
end

function Touch:hit(x, y)
  local z = self.zones
  if z.menu and inside(z.menu, x, y) then
    return "menu"
  end
  for i, r in ipairs(z.buttons) do
    if inside(r, x, y) then
      return i
    end
  end
  for _, dir in ipairs(DIRECTIONS) do
    if inside(z.pad[dir], x, y) then
      return dir
    end
  end
  return nil
end

function Touch:touchpressed(id, x, y)
  self:show()
  self.touches[id] = self:hit(x, y)
end

function Touch:touchmoved(id, x, y)
  if self.touches[id] ~= nil then
    self.touches[id] = self:hit(x, y)
  end
end

function Touch:touchreleased(id)
  self.touches[id] = nil
end

function Touch:held()
  local counts = {}
  for _, zone in pairs(self.touches) do
    if zone ~= nil then
      counts[zone] = (counts[zone] or 0) + 1
    end
  end
  return counts
end

function Touch:apply()
  local counts = self:held()
  for _, dir in ipairs(DIRECTIONS) do
    self.input:set_held(M.PAD[dir], (counts[dir] or 0) > 0)
  end
  for i, def in ipairs(M.BUTTONS) do
    self.input:set_held(def.key, (counts[i] or 0) > 0)
  end
  self.input:set_held(M.MENU.key, (counts.menu or 0) > 0)
end

return M