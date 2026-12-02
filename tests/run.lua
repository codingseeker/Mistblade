local H = require("tests.harness")

local modules = {
  "tests.test_rng",
  "tests.test_clock",
  "tests.test_eid",
  "tests.test_event",
  "tests.test_input",
  "tests.test_camera",
  "tests.test_log",
  "tests.test_config",
  "tests.test_json",
  "tests.test_serial",
  "tests.test_framebuffer",
  "tests.test_cultivation",
  "tests.test_collision",
  "tests.test_motion",
  "tests.test_player",
  "tests.test_world",
  "tests.test_game",
  "tests.test_run",
  "tests.test_asset",
  "tests.test_tilemap",
  "tests.test_maps",
  "tests.test_inventory",
  "tests.test_dialogue",
  "tests.test_effects",
  "tests.test_abilities",
  "tests.test_play",
  "tests.test_interactions",
  "tests.test_quest",
  "tests.test_equipment",
  "tests.test_platform",
  "tests.test_smoke",
}

for _, name in ipairs(modules) do
  require(name)
end

local function filter_arg()
  for i = 1, (arg and #arg or 0) do
    local value = arg[i]
    if type(value) == "string" and not value:find("[/\\]") and not value:find("%.lua$") then
      return value
    end
  end
  return nil
end

local ok = H.run({ filter = filter_arg() })
os.exit(ok and 0 or 1)