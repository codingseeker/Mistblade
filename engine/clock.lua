local M = {}

local Clock = {}
Clock.__index = Clock

function M.new()
  return setmetatable({ ticks = 0, paused = false }, Clock)
end

function Clock:advance(n)
  if self.paused or n == 0 then
    return
  end
  self.ticks = self.ticks + n
end

function Clock:step()
  self.ticks = self.ticks + 1
end

function Clock:pause()
  self.paused = true
end

function Clock:resume()
  self.paused = false
end

return M