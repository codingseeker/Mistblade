local json = require("engine.json")
local asset = require("engine.asset.asset")
local registry = require("engine.asset.registry")

local M = {}

local Manifest = {}
Manifest.__index = Manifest

function M.new(t)
  t = t or {}
  local assets = {}
  for i = 1, #(t.assets or {}) do
    assets[i] = asset.new(t.assets[i])
  end
  return setmetatable({ version = t.version or 0, assets = assets }, Manifest)
end


function M.read(fsys, path)
  local data, err = fsys(path)
  if not data then
    return nil, string.format("asset: open manifest %s: %s", path, tostring(err))
  end
  local decoded, derr = json.decode(data)
  if not decoded then
    return nil, string.format("asset: parse manifest %s: %s", path, tostring(derr))
  end
  return M.new(decoded)
end

function Manifest:build_registry()
  local r = registry.new()
  local ok, err = r:register_all(self.assets)
  if not ok then
    return nil, err
  end
  return r
end

return M