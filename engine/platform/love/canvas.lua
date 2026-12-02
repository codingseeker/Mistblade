




local M = {}

local LoveCanvas = {}
LoveCanvas.__index = LoveCanvas

local function set_color(c)
  love.graphics.setColor(c.R / 255, c.G / 255, c.B / 255, c.A / 255)
end

function M.new(width, height)
  local self = setmetatable({ width = width, height = height, images = {} }, LoveCanvas)
  self.canvas = love.graphics.newCanvas(width, height)
  self.canvas:setFilter("nearest", "nearest")
  return self
end

function LoveCanvas:resize(width, height)
  self.width = width
  self.height = height
  self.canvas = love.graphics.newCanvas(width, height)
  self.canvas:setFilter("nearest", "nearest")
  self.images = {}
end

function LoveCanvas:fill(c)
  set_color(c)
  love.graphics.rectangle("fill", 0, 0, self.width, self.height)
end

function LoveCanvas:fill_rect(x, y, w, h, c)
  set_color(c)
  love.graphics.rectangle("fill", x, y, w, h)
end

function LoveCanvas:stroke_rect(x, y, w, h, c)
  set_color(c)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x, y, w, h)
end

function LoveCanvas:love_image(src)
  local img = self.images[src]
  if img then
    return img
  end
  local data = love.image.newImageData(src.width, src.height)
  for y = 0, src.height - 1 do
    for x = 0, src.width - 1 do
      local r, g, b, a = src:get(x, y)
      if a > 0 then
        r = math.floor(r * 255 / a + 0.5)
        g = math.floor(g * 255 / a + 0.5)
        b = math.floor(b * 255 / a + 0.5)
      end
      data:setPixel(x, y, r / 255, g / 255, b / 255, a / 255)
    end
  end
  img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  self.images[src] = img
  return img
end

function LoveCanvas:draw_image(dst_x, dst_y, src, src_x, src_y, src_w, src_h, scale, flip_x, alpha)
  if src_x < 0 then src_x = 0 end
  if src_y < 0 then src_y = 0 end
  if src_x + src_w > src.width then src_w = src.width - src_x end
  if src_y + src_h > src.height then src_h = src.height - src_y end
  if src_w <= 0 or src_h <= 0 then
    return
  end
  scale = scale or 1
  local img = self:love_image(src)
  local quad = love.graphics.newQuad(src_x, src_y, src_w, src_h, src.width, src.height)
  love.graphics.setColor(1, 1, 1, (alpha or 255) / 255)
  local sx = flip_x and -scale or scale
  local ox = flip_x and src_w or 0
  love.graphics.draw(img, quad, dst_x, dst_y, 0, sx, scale, ox, 0)
end

function LoveCanvas:print(text, x, y, scale, c)
  if not self.font then
    self.font = love.graphics.newFont(10)
    self.font:setFilter("nearest", "nearest")
  end
  if c then
    set_color(c)
  else
    love.graphics.setColor(1, 1, 1, 1)
  end
  love.graphics.setFont(self.font)
  love.graphics.print(tostring(text), x, y, 0, scale or 1, scale or 1)
end

function LoveCanvas:measure(text, scale)
  if not self.font then
    self.font = love.graphics.newFont(10)
    self.font:setFilter("nearest", "nearest")
  end
  scale = scale or 1
  return self.font:getWidth(tostring(text)) * scale, self.font:getHeight() * scale
end

return M