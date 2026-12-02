


local M = {}

local Image = {}
Image.__index = Image

function M.new(width, height)
  local pixels = {}
  local count = width * height * 4
  for i = 1, count do
    pixels[i] = 0
  end
  return setmetatable({ width = width, height = height, pixels = pixels }, Image)
end

function Image:set(x, y, r, g, b, a)
  if x < 0 or y < 0 or x >= self.width or y >= self.height then
    return
  end
  local i = (y * self.width + x) * 4 + 1
  self.pixels[i] = r
  self.pixels[i + 1] = g
  self.pixels[i + 2] = b
  self.pixels[i + 3] = a
end

function Image:get(x, y)
  if x < 0 or y < 0 or x >= self.width or y >= self.height then
    return 0, 0, 0, 0
  end
  local i = (y * self.width + x) * 4 + 1
  return self.pixels[i], self.pixels[i + 1], self.pixels[i + 2], self.pixels[i + 3]
end

function M.solid(width, height, r, g, b, a)
  local img = M.new(width, height)
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      img:set(x, y, r, g, b, a)
    end
  end
  return img
end

return M