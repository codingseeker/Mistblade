local M = {}

function M.delta(speed, dt, dx, dy)
  if dx == 0 and dy == 0 then
    return 0, 0
  end
  local m = math.sqrt(dx * dx + dy * dy)
  return dx / m * speed * dt, dy / m * speed * dt
end

return M