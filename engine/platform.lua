local M = {}

local ANDROID = "Android"
local IOS = "iOS"
local OSX_NAMES = { ["OS X"] = true, OSX = true, macOS = true }
local MIN_WIDTH = 480
local MIN_HEIGHT = 320

local function love_table()
  local l = rawget(_G, "love")
  if type(l) == "table" then
    return l
  end
  return nil
end

function M.system()
  local l = love_table()
  if l and l.system and type(l.system.getOS) == "function" then
    local ok, name = pcall(l.system.getOS)
    if ok and type(name) == "string" and name ~= "" then
      return name
    end
  end
  if package.config:sub(1, 1) == "\\" then
    return "Windows"
  end
  return "Linux"
end

function M.is_windows()
  return M.system() == "Windows"
end

function M.is_macos()
  return OSX_NAMES[M.system()] == true
end

function M.is_linux()
  return M.system() == "Linux"
end

function M.is_android()
  return M.system() == ANDROID
end

function M.is_ios()
  return M.system() == IOS
end

function M.is_mobile()
  return M.is_android() or M.is_ios()
end

function M.has_touch()
  if M.is_mobile() then
    return true
  end
  local l = love_table()
  return l ~= nil and l.touch ~= nil and type(l.touch.getTouches) == "function"
end

function M.has_keyboard()
  if M.is_mobile() then
    return false
  end
  local l = love_table()
  return l ~= nil and l.keyboard ~= nil and type(l.keyboard.isDown) == "function"
end

function M.executable_suffix()
  return M.is_windows() and ".exe" or ""
end

function M.save_directory()
  local l = love_table()
  if l and l.filesystem and type(l.filesystem.getSaveDirectory) == "function" then
    local ok, dir = pcall(l.filesystem.getSaveDirectory)
    if ok and type(dir) == "string" and dir ~= "" then
      return (dir:gsub("\\", "/"):gsub("/+$", ""))
    end
  end
  return nil
end

function M.read(path)
  local l = love_table()
  if l and l.filesystem and type(l.filesystem.getInfo) == "function"
    and type(l.filesystem.read) == "function" and l.filesystem.getInfo(path) then
    local ok, data = pcall(l.filesystem.read, path)
    if ok and type(data) == "string" then
      return data
    end
  end
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local data = f:read("*a")
  f:close()
  return data
end

function M.write(path, data)
  local l = love_table()
  if l and l.filesystem and type(l.filesystem.write) == "function" then
    local ok = l.filesystem.write(path, data)
    if ok then
      return true
    end
  end
  local f = io.open(path, "wb")
  if not f then
    return false
  end
  f:write(data)
  f:close()
  return true
end

function M.exists(path)
  local l = love_table()
  if l and l.filesystem and type(l.filesystem.getInfo) == "function"
    and l.filesystem.getInfo(path) then
    return true
  end
  local f = io.open(path, "rb")
  if not f then
    return false
  end
  f:close()
  return true
end

function M.config_paths()
  local save = M.save_directory()
  local in_save = save and (save .. "/config.json") or nil
  if M.is_mobile() then
    if in_save then
      return { in_save, "config.json" }
    end
    return { "config.json" }
  end
  if in_save then
    return { "config.json", in_save }
  end
  return { "config.json" }
end

function M.config_text()
  for _, path in ipairs(M.config_paths()) do
    local data = M.read(path)
    if data then
      return data, path
    end
  end
  return nil
end

function M.screen_size()
  local l = love_table()
  if l and l.window and type(l.window.getMode) == "function" then
    local ok, mode = pcall(l.window.getMode, "current")
    if ok and type(mode) == "table" and type(mode.width) == "number"
      and type(mode.height) == "number" then
      return mode.width, mode.height
    end
  end
  return nil
end

function M.clamp(w, h, screen_w, screen_h)
  w = tonumber(w) or 0
  h = tonumber(h) or 0
  screen_w = tonumber(screen_w) or 0
  screen_h = tonumber(screen_h) or 0
  if screen_w > 0 and w > screen_w then
    w = screen_w
  end
  if screen_h > 0 and h > screen_h then
    h = screen_h
  end
  if w < MIN_WIDTH then
    w = MIN_WIDTH
  end
  if h < MIN_HEIGHT then
    h = MIN_HEIGHT
  end
  return math.floor(w), math.floor(h)
end

function M.window_size(w, h)
  if M.is_mobile() then
    return nil
  end
  local sw, sh = M.screen_size()
  return M.clamp(w, h, sw, sh)
end

return M