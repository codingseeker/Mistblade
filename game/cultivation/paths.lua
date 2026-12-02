local M = {}

M.Path = {
  Strength = 0,
  Defence = 1,
  Wisdom = 2,
  Refinement = 3,
  Healing = 4,
  Information = 5,
}

M.AllPaths = { 0, 1, 2, 3, 4, 5 }

M.FIELDS = { "strength", "defence", "wisdom", "refinement", "healing", "information" }

local NAMES = {
  [0] = "strength",
  [1] = "defence",
  [2] = "wisdom",
  [3] = "refinement",
  [4] = "healing",
  [5] = "information",
}

function M.name(path)
  return NAMES[path] or "unknown"
end

function M.valid(path)
  return path >= 0 and path <= 5
end

local PathSet = {}
PathSet.__index = PathSet

function M.new_set()
  return setmetatable({
    strength = 0,
    defence = 0,
    wisdom = 0,
    refinement = 0,
    healing = 0,
    information = 0,
  }, PathSet)
end

function M.set_from_table(t)
  local set = M.new_set()
  if t then
    for _, field in ipairs(M.FIELDS) do
      if t[field] ~= nil then
        set[field] = t[field]
      end
    end
  end
  return set
end

function PathSet:get(path)
  local field = M.FIELDS[path + 1]
  if not field then
    return 0
  end
  return self[field]
end

function PathSet:set(path, value)
  local field = M.FIELDS[path + 1]
  if field then
    self[field] = value
  end
end

function PathSet:add(path, value)
  self:set(path, self:get(path) + value)
end

function PathSet:sum()
  return self.strength + self.defence + self.wisdom + self.refinement + self.healing + self.information
end

return M