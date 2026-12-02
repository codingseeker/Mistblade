local M = {}

M.Key = {
  Unknown = 0,
  Up = 1,
  Down = 2,
  Left = 3,
  Right = 4,
  W = 5,
  A = 6,
  S = 7,
  D = 8,
  Space = 9,
  Enter = 10,
  Escape = 11,
  C = 12,
  Number1 = 13,
  Number2 = 14,
  Number3 = 15,
  Number4 = 16,
  Number5 = 17,
  Number6 = 18,
  Tab = 19,
  I = 20,
  J = 21,
  K = 22,
}

local State = {}
State.__index = State

M.State = State

function M.new_state()
  return setmetatable({ held = {} }, State)
end

function State:is_held(key)
  if self == nil then
    return false
  end
  return self.held[key] == true
end

function State:set_held(key, down)
  self.held[key] = down and true or false
end

function State:clear()
  self.held = {}
end

return M