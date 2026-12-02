local json = require("engine.json")

local M = {}

M.DEFAULTS = {
  window_title = "Gem Cultivation",
  window_width = 1280,
  window_height = 720,
  ticks_per_second = 60,
  log_level = "info",
  seed = 42,
}

local SCHEMA = {
  window_title = "string",
  window_width = "number",
  window_height = "number",
  ticks_per_second = "number",
  log_level = "string",
  seed = "number",
}

function M.default()
  local copy = {}
  for k, v in pairs(M.DEFAULTS) do
    copy[k] = v
  end
  return copy
end

function M.load(path)
  local cfg = M.default()

  local file = io.open(path, "rb")
  if not file then
    return cfg, nil
  end
  local data = file:read("*a")
  file:close()

  local decoded, err = json.decode(data)
  if not decoded then
    return nil, err
  end
  if type(decoded) ~= "table" then
    return nil, "config: top level must be an object"
  end

  for key, expected in pairs(SCHEMA) do
    local value = decoded[key]
    if value ~= nil then
      if type(value) ~= expected then
        return nil, string.format("config: field %q has wrong type", key)
      end
      cfg[key] = value
    end
  end
  return cfg, nil
end

return M