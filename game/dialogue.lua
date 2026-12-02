

local M = {}

local Dialogue = {}
Dialogue.__index = Dialogue

function M.new()
  return setmetatable({
    active = false,
    speaker = nil,
    lines = {},
    index = 1,
  }, Dialogue)
end

function Dialogue:open(speaker, lines)
  if type(lines) == "string" then
    lines = { lines }
  end
  self.active = true
  self.speaker = speaker
  self.lines = lines or {}
  self.index = 1
end

function Dialogue:current()
  if not self.active then
    return nil
  end
  return self.lines[self.index]
end


function Dialogue:advance()
  if not self.active then
    return false
  end
  if self.index < #self.lines then
    self.index = self.index + 1
    return true
  end
  self.active = false
  self.speaker = nil
  self.lines = {}
  self.index = 1
  return false
end

function Dialogue:close()
  self.active = false
  self.speaker = nil
  self.lines = {}
  self.index = 1
end

return M