local M = {}

local LEVELS = { debug = 1, info = 2, warn = 3, error = 4 }
local NAMES = { [1] = "DEBUG", [2] = "INFO", [3] = "WARN", [4] = "ERROR" }

local Logger = {}
Logger.__index = Logger

local function emit(writer, text)
  if type(writer) == "function" then
    writer(text)
  elseif type(writer) == "table" and writer.write then
    writer:write(text)
  else
    io.stdout:write(text)
  end
end

function M.new(level, writer)
  local threshold = LEVELS[level]
  if not threshold then
    return nil, string.format("slog: level %q is not a valid level", tostring(level))
  end
  return setmetatable({ level = threshold, writer = writer }, Logger)
end

function Logger:log(threshold, name, message, ...)
  if threshold < self.level then
    return
  end
  local parts = { "level=" .. name, "msg=" .. tostring(message) }
  local args = { ... }
  for i = 1, #args, 2 do
    parts[#parts + 1] = string.format("%s=%s", tostring(args[i]), tostring(args[i + 1]))
  end
  emit(self.writer, table.concat(parts, " ") .. "\n")
end

function Logger:debug(message, ...)
  return self:log(LEVELS.debug, NAMES[LEVELS.debug], message, ...)
end

function Logger:info(message, ...)
  return self:log(LEVELS.info, NAMES[LEVELS.info], message, ...)
end

function Logger:warn(message, ...)
  return self:log(LEVELS.warn, NAMES[LEVELS.warn], message, ...)
end

function Logger:error(message, ...)
  return self:log(LEVELS.error, NAMES[LEVELS.error], message, ...)
end

return M