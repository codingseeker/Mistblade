local M = {}

local Pipeline = {}
Pipeline.__index = Pipeline

function M.new(reg, loader, cache, logger)
  return setmetatable({
    registry = reg,
    loader = loader,
    cache = cache,
    log = logger,
  }, Pipeline)
end

function Pipeline:get_registry()
  return self.registry
end

function Pipeline:acquire(id)
  local a, err = self.registry:lookup(id)
  if not a then
    return nil, err
  end
  local v, ok = self.cache:get(id)
  if ok then
    return v
  end
  local img, lerr = self.loader:load(a)
  if not img then
    return nil, string.format("asset: load %s: %s", id, tostring(lerr))
  end
  local bytes = img.width * img.height
  self.cache:put(id, img, bytes)
  if self.log then
    self.log:debug("asset cached", "id", id, "bytes", bytes)
  end
  return img
end

function Pipeline:invalidate(id)
  self.cache:drop(id)
end

function Pipeline:flush()
  self.cache:clear()
end

function Pipeline:stats()
  return self.cache:stats()
end

return M