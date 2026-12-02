local M = {}

local State = {
  Pending = "pending",
  Active = "active",
  Completed = "completed",
  Claimed = "claimed",
}

M.State = State

local Quest = {}
Quest.__index = Quest

function M.new(id, title, objectives, rewards)
  objectives = objectives or {}
  rewards = rewards or {}
  return setmetatable({
    id = id,
    title = title,
    state = State.Pending,
    objectives = objectives,
    rewards = rewards,
    progress = {},
  }, Quest)
end

function Quest:__deserialize(data)
  self.id = data.id
  self.title = data.title
  self.state = data.state or State.Pending
  self.objectives = data.objectives or {}
  self.rewards = data.rewards or {}
  self.progress = data.progress or {}
  for k, v in pairs(self.progress) do
    if type(v) == "number" then
      self.progress[k] = v
    end
  end
end

function Quest:accept()
  if self.state == State.Pending then
    self.state = State.Active
    return true
  end
  return false
end

function Quest:advance(key, amount)
  if self.state ~= State.Active then
    return false
  end
  amount = amount or 1
  self.progress[key] = (self.progress[key] or 0) + amount
  if self:is_complete() then
    self.state = State.Completed
  end
  return true
end

function Quest:is_complete()
  for _, obj in ipairs(self.objectives) do
    local cur = self.progress[obj.key] or 0
    if cur < (obj.required or 0) then
      return false
    end
  end
  return true
end

function Quest:claim()
  if self.state == State.Completed then
    self.state = State.Claimed
    return true
  end
  return false
end

return M