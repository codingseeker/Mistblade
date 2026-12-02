local H = require("tests.harness")
local config = require("engine.config")
local input = require("engine.input")
local platform = require("engine.platform")
local touch = require("engine.platform.love.touch")
local hud = require("game.render.hud")

local function with_love(stub, fn)
  local previous = rawget(_G, "love")
  _G.love = stub
  local ok, err = pcall(fn)
  _G.love = previous
  if not ok then
    error(err, 0)
  end
end

local function fake_love(os_name, extra)
  local l = {
    system = { getOS = function() return os_name end },
    keyboard = { isDown = function() return false end },
    touch = { getTouches = function() return {} end },
    window = {},
    graphics = {},
    filesystem = {},
  }
  for k, v in pairs(extra or {}) do
    l[k] = v
  end
  return l
end

local function tmp_path(name)
  return os.tmpname() .. "-" .. name
end

H.test("platform detects the running operating system", function()
  H.eq(platform.system(), "Linux")
  with_love(fake_love("Windows"), function()
    H.eq(platform.system(), "Windows")
    H.truthy(platform.is_windows())
    H.falsy(platform.is_macos())
    H.falsy(platform.is_mobile())
    H.eq(platform.executable_suffix(), ".exe")
  end)
  with_love(fake_love("OS X"), function()
    H.truthy(platform.is_macos())
    H.falsy(platform.is_linux())
    H.eq(platform.executable_suffix(), "")
  end)
end)

H.test("platform recognises mobile runtimes", function()
  with_love(fake_love("Android"), function()
    H.truthy(platform.is_android())
    H.truthy(platform.is_mobile())
    H.truthy(platform.has_touch())
    H.falsy(platform.has_keyboard())
    H.eq(platform.window_size(1280, 720), nil)
  end)
  with_love(fake_love("iOS"), function()
    H.truthy(platform.is_ios())
    H.truthy(platform.is_mobile())
    H.truthy(platform.has_touch())
  end)
end)

H.test("platform clamps the window to the screen", function()
  H.eq(platform.clamp(1280, 720, nil, nil), 1280)
  H.eq(platform.clamp(1280, 720, 1920, 1080), 1280)
  local cw, ch = platform.clamp(1920, 1200, 1280, 720)
  H.eq(cw, 1280)
  H.eq(ch, 720)
  H.eq(platform.clamp(100, 100, 1280, 720), 480, 320)
  H.eq(platform.clamp(800.6, 600.2, 1280, 720), 800, 600)
end)

H.test("platform reports the save directory with posix separators", function()
  with_love(fake_love("Windows", {
    filesystem = { getSaveDirectory = function() return "C:\\Users\\dev\\AppData\\Roaming\\LOVE\\gem" end },
  }), function()
    H.eq(platform.save_directory(), "C:/Users/dev/AppData/Roaming/LOVE/gem")
  end)
  with_love(fake_love("Linux"), function()
    H.eq(platform.save_directory(), nil)
  end)
end)

H.test("platform searches the config file per platform", function()
  with_love(fake_love("Linux", {
    filesystem = { getSaveDirectory = function() return "/home/dev/.local/share/love/gem" end },
  }), function()
    H.deep(platform.config_paths(), {
      "config.json",
      "/home/dev/.local/share/love/gem/config.json",
    })
  end)
  with_love(fake_love("Android", {
    filesystem = { getSaveDirectory = function() return "/data/data/gem/files" end },
  }), function()
    H.deep(platform.config_paths(), {
      "/data/data/gem/files/config.json",
      "config.json",
    })
  end)
end)

H.test("platform reads and writes files through love when present", function()
  local files = { ["config.json"] = '{"window_width": 640}' }
  with_love(fake_love("Linux", {
    filesystem = {
      getSaveDirectory = function() return "/save" end,
      getInfo = function(name) return files[name] and { type = "file" } or nil end,
      read = function(name) return files[name] end,
      write = function(name, data) files[name] = data return true end,
    },
  }), function()
    local data = platform.config_text()
    H.eq(data, '{"window_width": 640}')
    H.eq(platform.config_paths()[1], "config.json")
    H.truthy(platform.exists("config.json"))
    H.falsy(platform.exists("missing.json"))
    H.truthy(platform.write("save.json", "{}"))
    H.eq(files["save.json"], "{}")
    H.eq(platform.read("save.json"), "{}")
    local decoded = require("engine.json").decode(data)
    H.eq(decoded.window_width, 640)
  end)
end)

H.test("platform falls back to io when love is absent", function()
  local path = tmp_path("gem-config.json")
  local decoded = require("engine.json")
  H.truthy(platform.write(path, decoded.encode({ ticks_per_second = 30 })))
  H.truthy(platform.exists(path))
  local data = platform.read(path)
  H.truthy(data)
  H.eq(require("engine.json").decode(data).ticks_per_second, 30)
  os.remove(path)
  H.falsy(platform.exists(path))
  H.eq(platform.read(path), nil)
  H.falsy(platform.write("/nonexistent-dir-gem/x.json", "{}"))
end)

H.test("config defaults stay untouched by platform detection", function()
  local cfg = config.default()
  H.eq(cfg.window_title, "Gem Cultivation")
  H.eq(cfg.ticks_per_second, 60)
  with_love(fake_love("Windows"), function()
    local w, h = platform.window_size(cfg.window_width, cfg.window_height)
    H.eq(w, cfg.window_width)
    H.eq(h, cfg.window_height)
  end)
end)

H.test("touch layout keeps every control on screen", function()
  local state = input.new_state()
  local t = touch.new(state)
  for _, size in ipairs({ { 1280, 720 }, { 800, 480 }, { 480, 320 }, { 1920, 1080 } }) do
    local zones = t:layout(size[1], size[2])
    H.eq(zones.width, size[1])
    for _, dir in ipairs({ "up", "down", "left", "right" }) do
      local r = zones.pad[dir]
      H.truthy(r.x >= 0 and r.y >= 0, dir .. " starts off screen")
      H.truthy(r.x + r.w <= size[1] + 1 and r.y + r.h <= size[2] + 1,
        dir .. " leaves the screen at " .. size[1] .. "x" .. size[2])
    end
    for i = 1, #touch.BUTTONS do
      local r = zones.buttons[i]
      H.truthy(r.x >= 0 and r.y >= 0 and r.x + r.w <= size[1] and r.y + r.h <= size[2],
        "button " .. i .. " leaves the screen at " .. size[1] .. "x" .. size[2])
    end
    H.truthy(zones.menu.x >= 0 and zones.menu.y >= 0)
    H.truthy(zones.menu.x + zones.menu.w <= size[1])
  end
end)

H.test("touch controls drive the shared input state", function()
  local state = input.new_state()
  local t = touch.new(state)
  local zones = t:layout(1280, 720)
  local pad = zones.pad.right
  t:touchpressed("a", pad.x + 4, pad.y + 4)
  t:apply()
  H.truthy(state:is_held(input.Key.Right))
  H.falsy(state:is_held(input.Key.Left))
  t:touchmoved("a", zones.pad.up.x + 2, zones.pad.up.y + 2)
  t:apply()
  H.falsy(state:is_held(input.Key.Right), "sliding off a direction must release it")
  H.truthy(state:is_held(input.Key.Up))
  t:touchreleased("a")
  t:apply()
  H.falsy(state:is_held(input.Key.Up))
  local button = zones.buttons[1]
  t:touchpressed("b", button.x + 2, button.y + 2)
  t:apply()
  H.truthy(state:is_held(input.Key.Space), "action button must press interact")
  t:touchreleased("b")
  t:apply()
  H.falsy(state:is_held(input.Key.Space))
  local menu = zones.menu
  t:touchpressed("c", menu.x + 2, menu.y + 2)
  t:apply()
  H.truthy(state:is_held(input.Key.Escape), "menu button must press escape")
  t:touchreleased("c")
  t:apply()
  H.falsy(state:is_held(input.Key.Escape))
end)

H.test("touch controls support diagonals and several fingers", function()
  local state = input.new_state()
  local t = touch.new(state)
  local zones = t:layout(1280, 720)
  t:touchpressed("1", zones.pad.up.x + 1, zones.pad.up.y + 1)
  t:touchpressed("2", zones.pad.right.x + 1, zones.pad.right.y + 1)
  t:touchpressed("3", zones.buttons[1].x + 1, zones.buttons[1].y + 1)
  t:apply()
  H.truthy(state:is_held(input.Key.Up))
  H.truthy(state:is_held(input.Key.Right))
  H.truthy(state:is_held(input.Key.Space))
  t:touchreleased("2")
  t:apply()
  H.falsy(state:is_held(input.Key.Right))
  H.truthy(state:is_held(input.Key.Up), "the remaining finger keeps its direction")
  H.truthy(state:is_held(input.Key.Space))
  t:reset()
  t:apply()
  H.falsy(state:is_held(input.Key.Up))
  H.falsy(state:is_held(input.Key.Space))
end)

H.test("touch controls map every button to a playable action", function()
  local state = input.new_state()
  local t = touch.new(state)
  local zones = t:layout(1280, 720)
  local expected = { input.Key.Space, input.Key.Number1, input.Key.C, input.Key.K }
  for i, key in ipairs(expected) do
    t:touchpressed(tostring(i), zones.buttons[i].x + 1, zones.buttons[i].y + 1)
  end
  t:apply()
  for _, key in ipairs(expected) do
    H.truthy(state:is_held(key), "button must hold key " .. tostring(key))
  end
  for i = 1, #touch.BUTTONS do
    t:touchreleased(tostring(i))
  end
  t:apply()
  for _, key in ipairs(expected) do
    H.falsy(state:is_held(key))
  end
end)

H.test("hud draws touch controls without a window", function()
  local state = input.new_state()
  local t = touch.new(state)
  t:layout(1280, 720)
  t:touchpressed("1", 10, 10)
  t:apply()
  local calls = { fill_rect = 0, stroke_rect = 0, print = 0 }
  local canvas = {
    width = 1280, height = 720,
    fill = function() end,
    fill_rect = function() calls.fill_rect = calls.fill_rect + 1 end,
    stroke_rect = function() calls.stroke_rect = calls.stroke_rect + 1 end,
    draw_image = function() end,
    print = function() calls.print = calls.print + 1 end,
    measure = function(text) return #tostring(text) * 6, 12 end,
  }
  local h = hud.new({
    get = function() return { width = 16, height = 24 } end,
  })
  h:draw_touch_controls(canvas, t)
  H.eq(calls.fill_rect, 9, "pad, buttons and menu are filled")
  H.eq(calls.stroke_rect, 9)
  H.eq(calls.print, 5, "four action buttons plus the menu button are labelled")
end)

H.test("touch controls stay hidden until a touch happens", function()
  local state = input.new_state()
  local t = touch.new(state)
  H.falsy(t.visible)
  t:layout(1280, 720)
  H.falsy(t.visible, "layout alone must not reveal the controls")
  t:touchpressed("1", 5, 5)
  H.truthy(t.visible, "the first touch reveals the controls")
  H.eq(touch.new(state, { visible = true }).visible, true)
end)

H.test("touch controls are absent on desktop by default", function()
  local p = require("game.play")
  H.eq(p.new({ logger = require("engine.log").new("error") }).touch, nil)
end)