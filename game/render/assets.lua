local pipeline = require("engine.asset.pipeline")
local registry = require("engine.asset.registry")
local cache = require("engine.asset.cache")
local loader = require("engine.asset.loader")
local asset = require("engine.asset.asset")
local kind = require("engine.asset.kind")

local M = {}

local ROOT = "assets/generated"

local function sprite(id, k, source, extra)
  extra = extra or {}
  extra.id = id
  extra.kind = k
  extra.source = source
  return asset.new(extra)
end

local function defs()
  local list = {
    sprite("terrain", kind.Terrain, "terrain.png", { frames = 14, frame_w = 16, frame_h = 16 }),
    sprite("ui_panel", kind.UI, "ui/panel.png"),
    sprite("ui_slot", kind.UI, "ui/slot.png"),
    sprite("ui_icons", kind.UI, "ui/icons.png", { frames = 4, frame_w = 16, frame_h = 16 }),
  }
  local chars = { "player", "villager", "elder", "cultivator" }
  for _, name in ipairs(chars) do
    list[#list + 1] = sprite("char_" .. name, kind.Character, "characters/" .. name .. ".png", {
      frames = 24, frame_w = 16, frame_h = 24,
    })
  end
  for _, name in ipairs({ "beast", "spirit" }) do
    list[#list + 1] = sprite("creature_" .. name, kind.Beast, "creatures/" .. name .. ".png", {
      frames = 4, frame_w = 24, frame_h = 20,
    })
  end
  for _, name in ipairs({
    "mote", "spark", "leaf", "qi", "star", "ring", "ring_gold", "slash", "smoke",
  }) do
    list[#list + 1] = sprite("effect_" .. name, kind.Effect, "effects/" .. name .. ".png")
  end
  for _, name in ipairs({
    "tree", "tree2", "pine", "bush", "rock", "jade_crystal", "lantern", "sign",
    "shrine", "house", "well", "dummy", "herb", "statue", "gate",
  }) do
    list[#list + 1] = sprite("prop_" .. name, kind.Prop, "props/" .. name .. ".png")
  end
  return list
end

local function default_read(root)
  return function(path)
    local full = path
    if root and root ~= "" then
      full = root .. "/" .. path
    end
    if love and love.filesystem and love.filesystem.getInfo then
      if not love.filesystem.getInfo(full) then
        return nil, "no such file"
      end
      return love.filesystem.read(full)
    end
    local f = io.open(full, "rb")
    if not f then
      return nil, "no such file"
    end
    local data = f:read("*a")
    f:close()
    return data
  end
end

local Assets = {}
Assets.__index = Assets

function M.new(opts)
  opts = opts or {}
  local reg = registry.new()
  reg:register_all(defs())
  local ld = loader.new(opts.root or ROOT, opts.logger, {
    read = opts.read or default_read(opts.root or ROOT),
    decode = opts.decode,
  })
  local ca = cache.new(0, opts.cache_bytes or 8 * 1024 * 1024)
  return setmetatable({
    pipeline = pipeline.new(reg, ld, ca, opts.logger),
  }, Assets)
end

function Assets:get(id)
  local a = self.pipeline:acquire(id)
  return a
end

function Assets:draw(canvas, id, x, y, opts)
  local a = self:get(id)
  if not a then
    return
  end
  opts = opts or {}
  local sx = opts.sx or 0
  local sy = opts.sy or 0
  local sw = opts.sw or a.width
  local sh = opts.sh or a.height
  canvas:draw_image(x, y, a, sx, sy, sw, sh, opts.scale or 1, opts.flip, opts.alpha)
end

function Assets:draw_char(canvas, id, dir, frame, x, y, scale, flip)
  local a = self:get(id)
  if not a then
    return
  end
  canvas:draw_image(x, y, a, frame * 16, dir * 24, 16, 24, scale or 1, flip)
end

function Assets:draw_tile(canvas, index, x, y, scale)
  local a = self:get("terrain")
  if not a then
    return
  end
  canvas:draw_image(x, y, a, index * 16, 0, 16, 16, scale or 1, false)
end

return M