local kind = require("engine.asset.kind")

local M = {}

local Asset = {}
Asset.__index = Asset

function M.new(t)
  t = t or {}
  return setmetatable({
    id = t.id,
    kind = t.kind,
    source = t.source,
    anchor_x = t.anchor_x or 0,
    anchor_y = t.anchor_y or 0,
    frames = t.frames or 0,
    frame_w = t.frame_w or 0,
    frame_h = t.frame_h or 0,
    tags = t.tags,
  }, Asset)
end

function M.valid(a)
  return a ~= nil
    and a.id ~= nil and a.id ~= ""
    and kind.valid(a.kind)
    and a.source ~= nil and a.source ~= ""
end

function Asset:valid()
  return M.valid(self)
end

function Asset:tostring()
  return string.format("%s[%s]", self.id, self.kind)
end

Asset.__tostring = Asset.tostring

return M