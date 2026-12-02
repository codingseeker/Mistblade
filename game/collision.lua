local M = {}

function M.aabb(x, y, w, h)
  return { x = x, y = y, w = w, h = h }
end

function M.overlaps(a, b)
  return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function M.contains(a, px, py)
  return px >= a.x and px < a.x + a.w and py >= a.y and py < a.y + a.h
end

return M