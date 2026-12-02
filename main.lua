local json = require("engine.json")
local config = require("engine.config")
local log = require("engine.log")
local input = require("engine.input")
local platform = require("engine.platform")
local run = require("engine.run.engine")
local love_canvas = require("engine.platform.love.canvas")
local love_touch = require("engine.platform.love.touch")
local play = require("game.play")

local SAVE_PATH = "save.json"

local KEY_MAP = {
  { "up", input.Key.Up },
  { "down", input.Key.Down },
  { "left", input.Key.Left },
  { "right", input.Key.Right },
  { "w", input.Key.W },
  { "a", input.Key.A },
  { "s", input.Key.S },
  { "d", input.Key.D },
  { "space", input.Key.Space },
  { "return", input.Key.Enter, { "kpenter" } },
  { "escape", input.Key.Escape },
  { "c", input.Key.C },
  { "tab", input.Key.Tab },
  { "i", input.Key.I },
  { "j", input.Key.J },
  { "k", input.Key.K },
  { "1", input.Key.Number1, { "kp1" } },
  { "2", input.Key.Number2, { "kp2" } },
  { "3", input.Key.Number3, { "kp3" } },
  { "4", input.Key.Number4, { "kp4" } },
  { "5", input.Key.Number5, { "kp5" } },
  { "6", input.Key.Number6, { "kp6" } },
}

local engine
local app
local canvas
local logger
local touch

local function load_config()
  local data, origin = platform.config_text()
  if data then
    local decoded = json.decode(data)
    if decoded and type(decoded) == "table" then
      local cfg = config.default()
      for k, v in pairs(cfg) do
        if type(decoded[k]) == type(v) then
          cfg[k] = decoded[k]
        end
      end
      return cfg, origin
    end
  end
  return config.default()
end

local function poll_keyboard()
  if not platform.has_keyboard() then
    return
  end
  for _, mapping in ipairs(KEY_MAP) do
    local down = love.keyboard.isDown(mapping[1])
    if not down and mapping[3] then
      for _, alt in ipairs(mapping[3]) do
        down = love.keyboard.isDown(alt)
        if down then break end
      end
    end
    engine.input:set_held(mapping[2], down)
  end
end

local function view_size()
  return love.graphics.getDimensions()
end

local function layout_touch()
  if not touch then
    return
  end
  local w, h = view_size()
  touch:layout(w, h)
end

local function save_game()
  local data, err = app:save()
  if not data then
    logger:error("save failed", "err", tostring(err))
    return
  end
  if not platform.write(SAVE_PATH, data) then
    logger:error("save write failed", "path", SAVE_PATH,
      "dir", tostring(platform.save_directory()))
    return
  end
  logger:info("game saved", "path", SAVE_PATH)
end

local function load_game()
  local data = platform.read(SAVE_PATH)
  if not data then
    logger:warn("no save file", "path", SAVE_PATH)
    return
  end
  local err = app:load(data)
  if err then
    logger:error("load failed", "err", tostring(err))
    return
  end
  logger:info("game loaded", "path", SAVE_PATH)
end

function love.load()
  local cfg, origin = load_config()
  logger = log.new(cfg.log_level)
  logger:info("application starting",
    "platform", platform.system(),
    "mobile", tostring(platform.is_mobile()),
    "touch", tostring(platform.has_touch()),
    "config", tostring(origin),
    "save_dir", tostring(platform.save_directory()),
    "title", cfg.window_title,
    "width", cfg.window_width,
    "height", cfg.window_height,
    "tps", cfg.ticks_per_second)

  local w, h = platform.window_size(cfg.window_width, cfg.window_height)
  if w and h then
    cfg.window_width, cfg.window_height = w, h
    love.window.setMode(w, h, { resizable = true, vsync = 1, minwidth = 480, minheight = 320 })
  end

  app = play.new({ logger = logger })
  local err
  engine, err = run.new(cfg, { log = logger })
  if not engine then
    logger:error("engine init failed", "err", tostring(err))
    love.event.quit(1)
    return
  end
  engine:init(app)

  love.window.setTitle(cfg.window_title)
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.graphics.setBackgroundColor(0, 0, 0)

  if platform.has_touch() then
    touch = love_touch.new(engine.input, { visible = platform.is_mobile() })
    app.touch = touch
    layout_touch()
  end
end

function love.update(dt)
  if not engine then return end
  poll_keyboard()
  if touch then
    touch:apply()
  end
  local err = engine:advance(dt)
  if err then
    logger:error("update failed", "err", tostring(err))
  end
end

function love.draw()
  if not engine or not app then return end
  local w, h = view_size()
  if not canvas or canvas.width ~= w or canvas.height ~= h then
    canvas = love_canvas.new(w, h)
    layout_touch()
  end
  love.graphics.setCanvas(canvas.canvas)
  love.graphics.clear(0, 0, 0, 1)
  app:draw(canvas)
  love.graphics.setCanvas()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(canvas.canvas, 0, 0)
end

function love.resize(w, h)
  if not engine then return end
  if canvas then
    canvas:resize(w, h)
  end
  layout_touch()
end

function love.touchpressed(id, x, y, dx, dy, pressure)
  if touch then
    touch:touchpressed(id, x, y)
  end
end

function love.touchmoved(id, x, y, dx, dy, pressure)
  if touch then
    touch:touchmoved(id, x, y)
  end
end

function love.touchreleased(id, x, y, dx, dy, pressure)
  if touch then
    touch:touchreleased(id, x, y)
  end
end

function love.keypressed(key)
  if not engine or not app then return end
  if key == "f5" then
    save_game()
  elseif key == "f9" then
    load_game()
  elseif key == "p" then
    app:toggle_pause()
  elseif key == "f" then
    engine:request_step()
  elseif key == "escape" then
    if not app:on_escape() then
      love.event.quit()
    end
  end
end

function love.quit()
  if engine then
    engine:shutdown()
  end
  if logger then
    logger:info("application shutdown complete")
  end
end