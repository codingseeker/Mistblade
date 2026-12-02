



local canvas = require("engine.render.canvas")

local M = {}

local Framebuffer = {}
Framebuffer.__index = Framebuffer

local function premultiply(c)
  local a = c.A
  return math.floor(c.R * a / 255), math.floor(c.G * a / 255), math.floor(c.B * a / 255), a
end

function M.new(width, height)
  local data = {}
  local count = width * height * 4
  for i = 1, count do
    data[i] = 0
  end
  return setmetatable({ width = width, height = height, data = data }, Framebuffer)
end

function Framebuffer:pixels()
  return self.data
end

function Framebuffer:pixel_at(x, y)
  if x < 0 or y < 0 or x >= self.width or y >= self.height then
    return canvas.color(0, 0, 0, 0)
  end
  local i = (y * self.width + x) * 4 + 1
  local d = self.data
  return canvas.color(d[i], d[i + 1], d[i + 2], d[i + 3])
end

local function rect_from_floats(x, y, w, h, fb)
  local x0 = math.floor(x)
  local y0 = math.floor(y)
  local x1 = math.ceil(x + w)
  local y1 = math.ceil(y + h)
  if x0 < 0 then x0 = 0 end
  if y0 < 0 then y0 = 0 end
  if x1 > fb.width then x1 = fb.width end
  if y1 > fb.height then y1 = fb.height end
  if x1 <= x0 or y1 <= y0 then
    return nil
  end
  return x0, y0, x1, y1
end

function Framebuffer:_paint_rect(x0, y0, x1, y1, r, g, b, a)
  for yy = y0, y1 - 1 do
    local row = yy * self.width * 4 + 1
    for xx = x0, x1 - 1 do
      local i = row + xx * 4
      self.data[i] = r
      self.data[i + 1] = g
      self.data[i + 2] = b
      self.data[i + 3] = a
    end
  end
end

function Framebuffer:fill(c)
  local r, g, b, a = premultiply(c)
  self:_paint_rect(0, 0, self.width, self.height, r, g, b, a)
end

function Framebuffer:fill_rect(x, y, w, h, c)
  local x0, y0, x1, y1 = rect_from_floats(x, y, w, h, self)
  if not x0 then
    return
  end
  local r, g, b, a = premultiply(c)
  self:_paint_rect(x0, y0, x1, y1, r, g, b, a)
end

function Framebuffer:stroke_rect(x, y, w, h, c)
  local x0, y0, x1, y1 = rect_from_floats(x, y, w, h, self)
  if not x0 then
    return
  end
  if x1 - x0 < 1 or y1 - y0 < 1 then
    return
  end
  local r, g, b, a = premultiply(c)
  self:_paint_rect(x0, y0, x1, y0 + 1, r, g, b, a)
  self:_paint_rect(x0, y1 - 1, x1, y1, r, g, b, a)
  self:_paint_rect(x0, y0, x0 + 1, y1, r, g, b, a)
  self:_paint_rect(x1 - 1, y0, x1, y1, r, g, b, a)
end

function Framebuffer:_blend(x, y, sr, sg, sb, sa)
  if x < 0 or y < 0 or x >= self.width or y >= self.height then
    return
  end
  if sa == 0 then
    return
  end
  local i = (y * self.width + x) * 4 + 1
  local d = self.data
  local dsa = sa * 0x101
  local da = d[i + 3] * 0x101
  if da == 0xffff and dsa == 0xffff then
    d[i] = sr
    d[i + 1] = sg
    d[i + 2] = sb
    d[i + 3] = 255
    return
  end
  local o = 0xffff - dsa
  local s_r, s_g, s_b = sr * 0x101, sg * 0x101, sb * 0x101
  local dr, dg, db = d[i] * 0x101, d[i + 1] * 0x101, d[i + 2] * 0x101
  local oa = math.floor(da * o / 0xffff) + dsa
  d[i] = math.floor((math.floor(dr * o / 0xffff) + s_r) / 256) % 256
  d[i + 1] = math.floor((math.floor(dg * o / 0xffff) + s_g) / 256) % 256
  d[i + 2] = math.floor((math.floor(db * o / 0xffff) + s_b) / 256) % 256
  d[i + 3] = math.floor(oa / 256) % 256
end

function Framebuffer:draw_image(dst_x, dst_y, src, src_x, src_y, src_w, src_h)
  if src_x < 0 then src_x = 0 end
  if src_y < 0 then src_y = 0 end
  local sw, sh = src.width, src.height
  if src_x + src_w > sw then src_w = sw - src_x end
  if src_y + src_h > sh then src_h = sh - src_y end
  if src_w <= 0 or src_h <= 0 then
    return
  end

  local dx0 = math.floor(dst_x)
  local dy0 = math.floor(dst_y)
  if dx0 < 0 then
    src_x = src_x - dx0
    src_w = src_w + dx0
    dx0 = 0
  end
  if dy0 < 0 then
    src_y = src_y - dy0
    src_h = src_h + dy0
    dy0 = 0
  end
  if dx0 + src_w > self.width then
    src_w = self.width - dx0
  end
  if dy0 + src_h > self.height then
    src_h = self.height - dy0
  end
  if src_w <= 0 or src_h <= 0 then
    return
  end

  for dy = 0, src_h - 1 do
    for dx = 0, src_w - 1 do
      local r, g, b, a = src:get(src_x + dx, src_y + dy)
      self:_blend(dx0 + dx, dy0 + dy, r, g, b, a)
    end
  end
end

return M