



local palette = require("game.render.palette")

local M = {}

local Effects = {}
Effects.__index = Effects

function M.new(rng)
  return setmetatable({ particles = {}, texts = {}, rng = rng }, Effects)
end

function Effects:rand()
  if self.rng then
    return self.rng()
  end
  return math.random()
end

function Effects:particle(id, x, y, opts)
  opts = opts or {}
  local life = opts.life or 0.5
  self.particles[#self.particles + 1] = {
    id = id,
    x = x, y = y,
    vx = opts.vx or 0,
    vy = opts.vy or 0,
    gravity = opts.gravity or 0,
    life = life,
    max = life,
    scale = opts.scale or 1,
    grow = opts.grow or 0,
  }
end

function Effects:burst(ids, x, y, opts)
  opts = opts or {}
  local count = opts.count or 6
  local speed = opts.speed or 30
  local spread = opts.spread or (math.pi * 2)
  local dir = opts.dir or 0
  local scale = opts.scale or 1
  local life = opts.life or 0.5
  local gravity = opts.gravity or 0
  for i = 1, count do
    local ang = dir + (self:rand() - 0.5) * spread
    local sp = speed * (0.5 + self:rand() * 0.75)
    self:particle(ids[((i - 1) % #ids) + 1], x, y, {
      vx = math.cos(ang) * sp,
      vy = math.sin(ang) * sp,
      gravity = gravity,
      life = life * (0.7 + self:rand() * 0.6),
      scale = scale,
    })
  end
end

function Effects:ring(id, x, y, opts)
  opts = opts or {}
  self:particle(id, x, y, {
    vx = 0, vy = 0,
    life = opts.life or 0.4,
    scale = opts.scale or 0.6,
    grow = opts.grow or 4,
  })
end

function Effects:float(text, x, y, color, opts)
  opts = opts or {}
  local life = opts.life or 0.9
  self.texts[#self.texts + 1] = {
    text = tostring(text),
    x = x, y = y,
    vy = opts.vy or -26,
    life = life,
    max = life,
    color = color or palette.white,
    scale = opts.scale or 1,
  }
end

function Effects:update(dt)
  local p = self.particles
  for i = #p, 1, -1 do
    local e = p[i]
    e.life = e.life - dt
    if e.life <= 0 then
      table.remove(p, i)
    else
      e.vy = e.vy + e.gravity * dt
      e.x = e.x + e.vx * dt
      e.y = e.y + e.vy * dt
      e.scale = e.scale + e.grow * dt
    end
  end
  local t = self.texts
  for i = #t, 1, -1 do
    local e = t[i]
    e.life = e.life - dt
    if e.life <= 0 then
      table.remove(t, i)
    else
      e.y = e.y + e.vy * dt
    end
  end
end

function Effects:clear()
  self.particles = {}
  self.texts = {}
end

function Effects:count()
  return #self.particles + #self.texts
end

function Effects:draw(canvas, assets, camera, view)
  local zoom = camera.zoom
  for _, e in ipairs(self.particles) do
    local sx, sy = camera:world_to_screen(e.x, e.y, view)
    local alpha = math.floor(255 * (e.life / e.max))
    assets:draw(canvas, e.id, sx - 4 * zoom, sy - 4 * zoom, {
      scale = zoom * e.scale,
      alpha = alpha,
    })
  end
  if canvas.print then
    for _, e in ipairs(self.texts) do
      local sx, sy = camera:world_to_screen(e.x, e.y, view)
      local a = e.color.A or 255
      canvas:print(e.text, math.floor(sx), math.floor(sy), zoom * e.scale, {
        R = e.color.R, G = e.color.G, B = e.color.B,
        A = math.floor(a * (e.life / e.max)),
      })
    end
  end
end

return M