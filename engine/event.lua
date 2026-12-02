local M = {}

local Bus = {}
Bus.__index = Bus

function M.new()
  return setmetatable({ handlers = {} }, Bus)
end

function Bus:subscribe(handler)
  self.handlers[#self.handlers + 1] = handler
end

function Bus:emit(event)
  for i = 1, #self.handlers do
    self.handlers[i](event)
  end
end

function Bus:len()
  return #self.handlers
end

return M