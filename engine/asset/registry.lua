local asset = require("engine.asset.asset")
local kind = require("engine.asset.kind")

local M = {}

local Registry = {}
Registry.__index = Registry

function M.new()
  return setmetatable({ assets = {} }, Registry)
end

function Registry:register(a)
  if not asset.valid(a) then
    return nil, string.format("asset: invalid asset %q", a and a.id or "")
  end
  if self.assets[a.id] ~= nil then
    return nil, string.format("asset: %s already registered", a.id)
  end
  self.assets[a.id] = a
  return true
end

function Registry:register_all(list)
  for i = 1, #(list or {}) do
    local ok, err = self:register(list[i])
    if not ok then
      return nil, err
    end
  end
  return true
end

function Registry:get(id)
  return self.assets[id], self.assets[id] ~= nil
end

function Registry:lookup(id)
  local a = self.assets[id]
  if a == nil then
    return nil, string.format("asset: unknown id %q", id)
  end
  return a
end

local function by_id(a, b)
  return tostring(a.id) < tostring(b.id)
end

function Registry:by_kind(k)
  local out = {}
  for _, a in pairs(self.assets) do
    if a.kind == k then
      out[#out + 1] = a
    end
  end
  table.sort(out, by_id)
  return out
end

function Registry:kinds()
  local seen = {}
  for _, a in pairs(self.assets) do
    seen[a.kind] = true
  end
  local out = {}
  for i = 1, #kind.All do
    if seen[kind.All[i]] then
      out[#out + 1] = kind.All[i]
    end
  end
  return out
end

function Registry:count()
  local n = 0
  for _ in pairs(self.assets) do
    n = n + 1
  end
  return n
end

function Registry:remove(id)
  if self.assets[id] == nil then
    return false
  end
  self.assets[id] = nil
  return true
end

return M