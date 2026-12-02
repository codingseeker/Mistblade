local M = {}

local Camera = {}
Camera.__index = Camera

function M.viewport(width, height)
  return { Width = width, Height = height }
end

function M.new(x, y, zoom)
  if zoom == nil or zoom <= 0 then
    zoom = 1
  end
  return setmetatable({ x = x, y = y, zoom = zoom }, Camera)
end

function Camera:position()
  return self.x, self.y
end

function Camera:set_position(x, y)
  self.x = x
  self.y = y
end

function Camera:move(dx, dy)
  self.x = self.x + dx
  self.y = self.y + dy
end

function Camera:get_zoom()
  return self.zoom
end

function Camera:set_zoom(zoom)
  if zoom > 0 then
    self.zoom = zoom
  end
end

function Camera:world_to_screen(wx, wy, view)
  return (wx - self.x) * self.zoom + view.Width / 2,
    (wy - self.y) * self.zoom + view.Height / 2
end

function Camera:screen_to_world(sx, sy, view)
  return self.x + (sx - view.Width / 2) / self.zoom,
    self.y + (sy - view.Height / 2) / self.zoom
end

return M