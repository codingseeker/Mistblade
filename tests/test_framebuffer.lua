local H = require("tests.harness")
local render = require("engine.render.canvas")
local fb = require("engine.render.framebuffer")
local image = require("engine.render.image")

local function expect(got, want, message)
  H.truthy(render.equal(got, want), (message or "color mismatch") .. string.format(
    ": got {R=%s,G=%s,B=%s,A=%s}",
    tostring(got.R), tostring(got.G), tostring(got.B), tostring(got.A)
  ))
end

H.test("framebuffer starts transparent", function()
  local f = fb.new(4, 3)
  for x = 0, 3 do
    for y = 0, 2 do
      expect(f:pixel_at(x, y), render.color(0, 0, 0, 0), "(" .. x .. "," .. y .. ")")
    end
  end
end)

H.test("fill paints every pixel", function()
  local f = fb.new(8, 8)
  local c = render.color(16, 24, 32, 255)
  f:fill(c)
  for x = 0, 7 do
    for y = 0, 7 do
      expect(f:pixel_at(x, y), c, "(" .. x .. "," .. y .. ")")
    end
  end
end)

H.test("fill_rect paints inside only", function()
  local f = fb.new(10, 10)
  f:fill(render.color(1, 1, 1, 255))
  local c = render.color(200, 0, 0, 255)
  f:fill_rect(2, 3, 4, 2, c)
  for x = 2, 5 do
    for y = 3, 4 do
      expect(f:pixel_at(x, y), c, "inside (" .. x .. "," .. y .. ")")
    end
  end
  for _, p in ipairs({ { 1, 3 }, { 6, 3 }, { 2, 2 }, { 2, 5 }, { 0, 0 }, { 9, 9 } }) do
    expect(f:pixel_at(p[1], p[2]), render.color(1, 1, 1, 255), "outside (" .. p[1] .. "," .. p[2] .. ")")
  end
end)

H.test("fill_rect rounds fractional bounds", function()
  local f = fb.new(20, 20)
  f:fill(render.color(1, 1, 1, 255))
  local c = render.color(9, 9, 9, 255)
  f:fill_rect(2.4, 3.6, 4.2, 2.1, c)
  for x = 2, 6 do
    for y = 3, 5 do
      expect(f:pixel_at(x, y), c, "(" .. x .. "," .. y .. ")")
    end
  end
end)

H.test("fill_rect clamps to bounds and ignores out-of-range", function()
  local f = fb.new(10, 10)
  f:fill(render.color(2, 2, 2, 255))
  local c = render.color(7, 7, 7, 255)
  f:fill_rect(-5, -5, 20, 20, c)
  for x = 0, 9 do
    for y = 0, 9 do
      expect(f:pixel_at(x, y), c)
    end
  end
end)

H.test("fill_rect fully out of bounds is harmless", function()
  local f = fb.new(10, 10)
  f:fill(render.color(3, 3, 3, 255))
  f:fill_rect(20, 20, 5, 5, render.color(1, 1, 1, 255))
  f:fill_rect(-20, -20, 5, 5, render.color(1, 1, 1, 255))
  for x = 0, 9 do
    for y = 0, 9 do
      expect(f:pixel_at(x, y), render.color(3, 3, 3, 255))
    end
  end
end)

H.test("fill_rect ignores non-positive sizes", function()
  local f = fb.new(8, 8)
  f:fill(render.color(4, 4, 4, 255))
  f:fill_rect(1, 1, -3, 3, render.color(5, 5, 5, 255))
  f:fill_rect(1, 1, 3, 0, render.color(5, 5, 5, 255))
  for x = 0, 7 do
    for y = 0, 7 do
      expect(f:pixel_at(x, y), render.color(4, 4, 4, 255))
    end
  end
end)

H.test("stroke_rect paints border only", function()
  local f = fb.new(12, 12)
  f:fill(render.color(6, 6, 6, 255))
  local c = render.color(10, 10, 10, 255)
  f:stroke_rect(2, 2, 6, 5, c)
  for x = 2, 7 do
    expect(f:pixel_at(x, 2), c, "top " .. x)
    expect(f:pixel_at(x, 6), c, "bottom " .. x)
  end
  for y = 2, 6 do
    expect(f:pixel_at(2, y), c, "left " .. y)
    expect(f:pixel_at(7, y), c, "right " .. y)
  end
  expect(f:pixel_at(4, 4), render.color(6, 6, 6, 255), "interior")
end)

H.test("premultiplied alpha is stored", function()
  local f = fb.new(2, 2)
  f:fill(render.color(128, 255, 64, 128))
  local got = f:pixel_at(0, 0)
  expect(got, render.color(math.floor(128 * 128 / 255), 128, math.floor(64 * 128 / 255), 128))
end)

H.test("draw_image paints the source", function()
  local f = fb.new(10, 10)
  local src = image.solid(4, 4, 200, 0, 100, 255)
  f:draw_image(2, 3, src, 0, 0, 4, 4)
  for dx = 0, 9 do
    for dy = 0, 9 do
      local got = f:pixel_at(dx, dy)
      local inside = dx >= 2 and dx < 6 and dy >= 3 and dy < 7
      if inside then
        expect(got, render.color(200, 0, 100, 255), "inside " .. dx .. "," .. dy)
      else
        expect(got, render.color(0, 0, 0, 0), "outside " .. dx .. "," .. dy)
      end
    end
  end
end)

H.test("draw_image honours a sub-region", function()
  local f = fb.new(8, 8)
  local src = image.solid(8, 8, 10, 0, 0, 255)
  src:set(3, 2, 0, 220, 0, 255)
  f:draw_image(1, 1, src, 2, 1, 3, 2)
  expect(f:pixel_at(1, 1), render.color(10, 0, 0, 255))
  expect(f:pixel_at(2, 2), render.color(0, 220, 0, 255))
  expect(f:pixel_at(0, 0), render.color(0, 0, 0, 0))
end)

H.test("draw_image alpha blends over destination", function()
  local f = fb.new(8, 8)
  f:fill(render.color(0, 0, 255, 255))
  local src = image.solid(4, 4, 128, 0, 0, 128)
  f:draw_image(0, 0, src, 0, 0, 4, 4)
  expect(f:pixel_at(0, 0), render.color(128, 0, 127, 255))
end)

H.test("draw_image clips a negative destination", function()
  local f = fb.new(8, 8)
  local src = image.solid(4, 4, 180, 0, 0, 255)
  f:draw_image(-2, -2, src, 0, 0, 4, 4)
  for x = 0, 1 do
    for y = 0, 1 do
      expect(f:pixel_at(x, y), render.color(180, 0, 0, 255))
    end
  end
  expect(f:pixel_at(2, 2), render.color(0, 0, 0, 0))
end)

H.test("draw_image fully out of bounds is harmless", function()
  local f = fb.new(8, 8)
  f:fill(render.color(4, 4, 4, 255))
  local src = image.solid(4, 4, 99, 0, 0, 255)
  f:draw_image(80, 80, src, 0, 0, 4, 4)
  f:draw_image(-40, -40, src, 0, 0, 4, 4)
  for x = 0, 7 do
    for y = 0, 7 do
      expect(f:pixel_at(x, y), render.color(4, 4, 4, 255))
    end
  end
end)

return H