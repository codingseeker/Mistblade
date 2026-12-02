local H = require("tests.harness")
local abilities = require("game.abilities")
local cultivation = require("game.cultivation.cultivation")
local paths = require("game.cultivation.paths")

local function make()
  local cult = cultivation.new()
  local fake = { cultivation = function() return cult end }
  return abilities.new(fake), cult
end

H.test("ability locked until path opened", function()
  local ab = make()
  local def, reason = ab:trigger(1)
  H.falsy(def)
  H.truthy(reason)
  H.truthy(reason:find("strength"))
end)

H.test("ability spends qi and sets cooldown", function()
  local ab, cult = make()
  cult.paths:add(paths.Path.Strength, 20)
  cult.qi = 100
  local def = ab:trigger(1)
  H.truthy(def)
  H.eq(def.id, "spirit_palm")
  H.eq(cult.qi, 75)
  H.truthy(ab:remaining(def) > 0)
  local again, reason = ab:trigger(1)
  H.falsy(again)
  H.eq(reason, "recharging")
end)

H.test("ability cooldown expires", function()
  local ab, cult = make()
  cult.paths:add(paths.Path.Strength, 20)
  cult.qi = 100
  local def = ab:trigger(1)
  ab:update(def.cooldown + 0.01)
  H.eq(ab:remaining(def), 0)
  H.truthy(ab:trigger(1))
end)

H.test("ability blocked without enough qi", function()
  local ab, cult = make()
  cult.paths:add(paths.Path.Strength, 20)
  cult.qi = 5
  local def, reason = ab:trigger(1)
  H.falsy(def)
  H.eq(reason, "not enough qi")
  H.eq(cult.qi, 5)
end)

H.test("ability unknown index", function()
  local ab = make()
  local def, reason = ab:trigger(99)
  H.falsy(def)
  H.eq(reason, "unknown ability")
end)

H.test("strike damage scales with strength", function()
  local cult = cultivation.new()
  H.eq(abilities.strike_damage(cult), 8)
  cult.paths:add(paths.Path.Strength, 120)
  H.eq(abilities.strike_damage(cult), 8 + 10)
end)

H.test("every path has an ability definition", function()
  local seen = {}
  for _, def in ipairs(abilities.Definitions) do
    H.truthy(paths.valid(def.path))
    H.falsy(seen[def.path])
    seen[def.path] = true
  end
  H.eq(#abilities.Definitions, 6)
end)