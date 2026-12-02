local H = require("tests.harness")
local config = require("engine.config")

local function write_temp(contents)
  local path = os.tmpname()
  local file = assert(io.open(path, "wb"))
  file:write(contents)
  file:close()
  return path
end

H.test("config missing file returns defaults", function()
  local cfg, err = config.load(os.tmpname() .. ".missing")
  H.falsy(err)
  H.deep(cfg, config.default())
end)

H.test("config applies overrides and keeps untouched defaults", function()
  local path = write_temp([[{"window_title":"Test","ticks_per_second":120,"seed":7}]])
  local cfg, err = config.load(path)
  os.remove(path)
  H.falsy(err)
  H.eq(cfg.window_title, "Test")
  H.eq(cfg.ticks_per_second, 120)
  H.eq(cfg.seed, 7)
  H.eq(cfg.window_width, config.default().window_width)
end)

H.test("config rejects malformed json", function()
  local path = write_temp("{not json")
  local cfg, err = config.load(path)
  os.remove(path)
  H.falsy(cfg)
  H.truthy(err)
end)

H.test("config rejects wrong field type", function()
  local path = write_temp([[{"seed":"seven"}]])
  local cfg, err = config.load(path)
  os.remove(path)
  H.falsy(cfg)
  H.truthy(err)
end)

return H