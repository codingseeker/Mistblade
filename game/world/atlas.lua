local builder = require("game.world.builder")
local nav = require("game.world.nav")
local tileset = require("game.world.tileset")

local M = {}

M.SPEC_FILES = {
  qinghe = "game.world.specs.qinghe_valley",
  sect = "game.world.specs.skyreach_sect",
  mistwood = "game.world.specs.mistwood_wilderness",
  library = "game.world.specs.sect_library",
  alchemy = "game.world.specs.alchemy_pavilion",
  cavern = "game.world.specs.emerald_cave",
  hall = "game.world.specs.ruined_hall",
}

M.order = { "qinghe", "sect", "mistwood", "library", "alchemy", "cavern", "hall" }
M.start = "qinghe"

M.links = {
  { "qinghe", "sect" },
  { "qinghe", "mistwood" },
  { "qinghe", "cavern" },
  { "qinghe", "hall" },
  { "sect", "mistwood" },
  { "sect", "library" },
  { "sect", "alchemy" },
}

M.legacy = {
  ["The Jade Shore"] = "qinghe",
  ["The Quiet Garden"] = "sect",
  ["The Jade Hollow"] = "mistwood",
  ["The Azure Peak"] = "cavern",
  ["The Misty Marsh"] = "hall",
}

local cache = {}
local spec_cache = {}

function M.spec(key)
  local cached = spec_cache[key]
  if cached then
    return cached
  end
  local file = M.SPEC_FILES[key]
  if not file then
    return nil, string.format("atlas: unknown region key %q", tostring(key))
  end
  local spec = require(file)
  spec_cache[key] = spec
  return spec
end

function M.name(key)
  local spec = M.spec(key)
  return spec and spec.name or nil
end

function M.key_for_name(name)
  for _, key in ipairs(M.order) do
    if M.name(key) == name then
      return key
    end
  end
  return nil
end

function M.map(key)
  local built = cache[key]
  if built then
    return built
  end
  local spec, err = M.spec(key)
  if not spec then
    return nil, err
  end
  local map = builder.build(spec)
  cache[key] = map
  return map
end

function M.cached(key)
  return cache[key]
end

function M.forget(key)
  if key then
    cache[key] = nil
  else
    cache = {}
  end
end

function M.neighbors(key)
  local out = {}
  for _, link in ipairs(M.links) do
    if link[1] == key then
      out[#out + 1] = link[2]
    elseif link[2] == key then
      out[#out + 1] = link[1]
    end
  end
  return out
end

function M.linked(key_a, key_b)
  for _, link in ipairs(M.links) do
    if (link[1] == key_a and link[2] == key_b) or (link[1] == key_b and link[2] == key_a) then
      return true
    end
  end
  return false
end

function M.interior(key)
  local spec = M.spec(key)
  return spec ~= nil and spec.interior == true
end

function M.graph_reachable()
  local seen = { [M.start] = true }
  local queue = { M.start }
  local head = 1
  while head <= #queue do
    local key = queue[head]
    head = head + 1
    for _, other in ipairs(M.neighbors(key)) do
      if not seen[other] then
        seen[other] = true
        queue[#queue + 1] = other
      end
    end
  end
  local missing = {}
  for _, key in ipairs(M.order) do
    if not seen[key] then
      missing[#missing + 1] = key
    end
  end
  return missing
end

function M.validate(key)
  local problems = {}
  local map, err = M.map(key)
  if not map then
    return { err }
  end
  if map.name ~= M.name(key) then
    problems[#problems + 1] = string.format("map name %q does not match registry", tostring(map.name))
  end
  if map.w <= 0 or map.h <= 0 then
    problems[#problems + 1] = "invalid map dimensions"
  end
  for y = 1, map.h do
    for x = 1, map.w do
      if not tileset.is_valid(map:get(x, y)) then
        problems[#problems + 1] = string.format("tile id %s at %d,%d", tostring(map:get(x, y)), x, y)
        y = map.h
        break
      end
    end
  end
  for _, d in ipairs(map.decor) do
    if not builder.PROP[d.name] then
      problems[#problems + 1] = string.format("unknown prop %q at %d,%d", tostring(d.name), d.tx, d.ty)
    end
  end
  local spawn = map.spawn
  if not spawn then
    problems[#problems + 1] = "map has no spawn point"
    return problems
  end
  if not nav.point_clear(map, map.colliders, spawn.tx, spawn.ty) then
    problems[#problems + 1] = string.format("spawn %d,%d is blocked", spawn.tx, spawn.ty)
    return problems
  end

  local seen, cols = nav.flood_from_tile(map, map.colliders, spawn.tx, spawn.ty)
  local occupied_poi = {}

  local function check_reach(tx, ty, label)
    if not nav.point_clear(map, map.colliders, tx, ty) then
      problems[#problems + 1] = string.format("%s at %d,%d is blocked", label, tx, ty)
      return
    end
    if not nav.reaches_tile(seen, cols, map, tx, ty) then
      problems[#problems + 1] = string.format("%s at %d,%d is unreachable", label, tx, ty)
    end
  end

  local function claim(tx, ty, label)
    local key = ty .. "," .. tx
    if occupied_poi[key] then
      problems[#problems + 1] = string.format("%s shares tile %d,%d with %s", label, tx, ty, occupied_poi[key])
      return
    end
    occupied_poi[key] = label
  end

  for _, e in ipairs(map.exits) do
    claim(e.tx, e.ty, "exit " .. e.name)
    local target_key = M.key_for_name(e.target)
    if not target_key then
      problems[#problems + 1] = string.format("exit %s targets unknown region %q", e.name, tostring(e.target))
    elseif not M.linked(key, target_key) then
      problems[#problems + 1] = string.format("exit %s targets unlinked region %q", e.name, tostring(e.target))
    end
    check_reach(e.tx, e.ty, "exit " .. e.name)
  end

  for _, it in ipairs(map.interactables) do
    claim(it.tx, it.ty, "interactable " .. it.name)
    check_reach(it.tx, it.ty, "interactable " .. it.name)
  end

  for _, npc in ipairs(map.npcs) do
    claim(npc.tx, npc.ty, "npc " .. npc.name)
    check_reach(npc.tx, npc.ty, "npc " .. npc.name)
  end

  for _, cr in ipairs(map.creatures) do
    claim(cr.tx, cr.ty, "creature " .. cr.role)
    check_reach(cr.tx, cr.ty, "creature " .. cr.role)
  end

  return problems
end

function M.validate_all()
  local report = {}
  for _, key in ipairs(M.order) do
    report[key] = M.validate(key)
  end
  return report
end

return M