local asset = require("engine.asset.asset")

local M = {}

local FileLoader = {}
FileLoader.__index = FileLoader



local function default_read(root)
  return function(path)
    local full = path
    if root and root ~= "" then
      full = root .. "/" .. path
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

local function default_decode()
  if love and love.image and love.filesystem then
    local image = require("engine.render.image")
    return function(bytes, source)
      local ok, filedata = pcall(love.filesystem.newFileData, bytes, source)
      if not ok then
        return nil, filedata
      end
      local ok2, data = pcall(love.image.newImageData, filedata)
      if not ok2 then
        return nil, data
      end
      local w, h = data:getDimensions()
      local img = image.new(w, h)
      for y = 0, h - 1 do
        for x = 0, w - 1 do
          local r, g, b, a = data:getPixel(x, y)
          img:set(x, y, math.floor(r * a * 255 + 0.5), math.floor(g * a * 255 + 0.5),
            math.floor(b * a * 255 + 0.5), math.floor(a * 255 + 0.5))
        end
      end
      return img
    end
  end
  return nil
end

function M.new(root, logger, opts)
  opts = opts or {}
  return setmetatable({
    root = root,
    logger = logger,
    read = opts.read or default_read(root),
    decode = opts.decode or default_decode(),
  }, FileLoader)
end

function FileLoader:load(a)
  if not asset.valid(a) then
    return nil, string.format("asset: invalid asset %q", a and a.id or "")
  end
  local bytes, rerr = self.read(a.source)
  if not bytes then
    return nil, string.format("asset: open %s: %s", a.source, tostring(rerr))
  end
  if not self.decode then
    return nil, string.format("asset: decode %s: no image decoder available", a.source)
  end
  local img, derr = self.decode(bytes, a.source)
  if not img then
    return nil, string.format("asset: decode %s: %s", a.source, tostring(derr))
  end
  if self.logger then
    self.logger:debug("asset decoded", "id", a.id, "source", a.source,
      "width", img.width, "height", img.height)
  end
  return img
end

return M