local json = require("engine.json")

local M = {}

M.VERSION = 1

local function to_plain(value, seen)
  if type(value) ~= "table" then
    return value
  end
  if seen[value] then
    error("serial: cyclic value")
  end
  seen[value] = true

  local plain
  if value.__serialize then
    plain = to_plain(value:__serialize(), seen)
  else
    plain = {}
    local mark = json.mark(value)
    if mark == "array" then
      json.arr(plain)
    elseif mark == "object" then
      json.obj(plain)
    end
    for k, v in pairs(value) do
      if type(v) ~= "function" then
        plain[k] = to_plain(v, seen)
      end
    end
  end

  seen[value] = nil
  return plain
end

function M.marshal(value)
  local plain = to_plain(value, {})
  return json.encode({ version = M.VERSION, state = plain })
end

function M.unmarshal(data, target)
  local decoded, err = json.decode(data)
  if not decoded then
    return nil, err
  end
  local version = decoded.version or 0
  if version ~= M.VERSION then
    return nil, string.format("serial: unsupported version %s, want %d", tostring(version), M.VERSION)
  end
  local state = decoded.state
  if state == nil then
    state = {}
  end
  if target == nil then
    return state
  end
  if type(target) == "table" and target.__deserialize then
    target:__deserialize(state)
    return target
  end
  for k, v in pairs(state) do
    target[k] = v
  end
  return target
end

return M