local M = {}

local eid = {}
eid.__index = eid

function M.new_generator()
  return setmetatable({ NextID = 1 }, eid)
end

function eid:generate()
  local id = self.NextID
  self.NextID = self.NextID + 1
  return id
end

return M