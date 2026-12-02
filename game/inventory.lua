

local M = {}

local Inventory = {}
Inventory.__index = Inventory

function M.new()
  return setmetatable({ items = {}, order = {}, capacity = 20 }, Inventory)
end

function Inventory:add(id, name, count)
  count = count or 1
  if count <= 0 then
    return 0
  end
  local entry = self.items[id]
  if entry == nil then
    if #self.order >= self.capacity then
      return 0
    end
    entry = { id = id, name = name or id, count = 0 }
    self.items[id] = entry
    self.order[#self.order + 1] = id
  end
  entry.count = entry.count + count
  return count
end

function Inventory:count(id)
  local entry = self.items[id]
  return entry and entry.count or 0
end

function Inventory:has(id)
  return self:count(id) > 0
end

function Inventory:remove(id, count)
  count = count or 1
  local entry = self.items[id]
  if entry == nil or entry.count < count then
    return false
  end
  entry.count = entry.count - count
  if entry.count <= 0 then
    self.items[id] = nil
    local out = {}
    for _, v in ipairs(self.order) do
      if v ~= id then
        out[#out + 1] = v
      end
    end
    self.order = out
  end
  return true
end

function Inventory:list()
  local out = {}
  for _, id in ipairs(self.order) do
    out[#out + 1] = self.items[id]
  end
  return out
end

function Inventory:is_empty()
  return #self.order == 0
end

return M