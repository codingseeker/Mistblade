local collision = require("game.collision")

local M = {}

M.STEP = 4

local function cols_for(map)
  return math.floor(map:pixel_width() / M.STEP)
end

local function rows_for(map)
  return math.floor(map:pixel_height() / M.STEP)
end

function M.hit_rect(colliders, x, y, w, h)
  local probe = collision.aabb(x, y, w, h)
  for _, c in ipairs(colliders or {}) do
    if collision.overlaps(probe, collision.aabb(c.x, c.y, c.w, c.h)) then
      return true
    end
  end
  return false
end

function M.blocked(map, colliders, x, y)
  if map:solid_px(x, y) then
    return true
  end
  return M.hit_rect(colliders, x - 0.5, y - 0.5, 1, 1)
end

function M.center_of(map, tx, ty)
  return map:tile_center(tx), map:tile_center(ty)
end

function M.flood(map, colliders, px, py)
  local cols, rows = cols_for(map), rows_for(map)
  local seen = {}
  local start = math.floor(px / M.STEP) + (math.floor(py / M.STEP)) * cols
  local queue = { start }
  seen[start] = true
  local head = 1
  local steps = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
  while head <= #queue do
    local index = queue[head]
    head = head + 1
    local cx = index % cols
    local cy = (index - cx) / cols
    for _, d in ipairs(steps) do
      local nx, ny = cx + d[1], cy + d[2]
      if nx >= 0 and ny >= 0 and nx < cols and ny < rows then
        local key = nx + ny * cols
        if not seen[key] then
          local x = nx * M.STEP + M.STEP / 2
          local y = ny * M.STEP + M.STEP / 2
          if not M.blocked(map, colliders, x, y) then
            seen[key] = true
            queue[#queue + 1] = key
          end
        end
      end
    end
  end
  return seen, cols
end

function M.reaches(seen, cols, px, py)
  local cx = math.floor(px / M.STEP)
  local cy = math.floor(py / M.STEP)
  for _, o in ipairs({ { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
    local nx, ny = cx + o[1], cy + o[2]
    if nx >= 0 and ny >= 0 and seen[nx + ny * cols] then
      return true
    end
  end
  return false
end

function M.flood_from_tile(map, colliders, tx, ty)
  local px, py = M.center_of(map, tx, ty)
  local seen, cols = M.flood(map, colliders, px, py)
  return seen, cols
end

function M.point_clear(map, colliders, tx, ty, w, h)
  local px, py = M.center_of(map, tx, ty)
  w = w or 10
  h = h or 10
  local x0, y0 = px - w / 2, py - h / 2
  local corners = {
    { x0, y0 }, { x0 + w, y0 }, { x0, y0 + h }, { x0 + w, y0 + h },
    { px, py },
  }
  for _, c in ipairs(corners) do
    if M.blocked(map, colliders, c[1], c[2]) then
      return false
    end
  end
  return true
end

function M.reaches_tile(seen, cols, map, tx, ty)
  local px, py = M.center_of(map, tx, ty)
  return M.reaches(seen, cols, px, py)
end

return M