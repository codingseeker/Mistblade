local H = require("tests.harness")
local json = require("engine.json")
local image = require("engine.render.image")
local kind = require("engine.asset.kind")
local asset = require("engine.asset.asset")
local registry = require("engine.asset.registry")
local cache = require("engine.asset.cache")
local manifest = require("engine.asset.manifest")
local loader = require("engine.asset.loader")
local pipeline = require("engine.asset.pipeline")

local function solid(w, h, r, g, b, a)
  return image.solid(w, h, r or 10, g or 20, b or 30, a or 255)
end

local function counting_loader(w, h)
  local l = { calls = 0 }
  function l:load(_)
    self.calls = self.calls + 1
    return solid(w or 2, h or 2)
  end
  return l
end

H.test("kind valid and invalid", function()
  for _, k in ipairs(kind.All) do
    H.truthy(kind.valid(k), k)
  end
  H.falsy(kind.valid("nope"))
  H.falsy(kind.valid(nil))
end)

H.test("asset valid and string", function()
  local a = asset.new({ id = "x", kind = kind.Terrain, source = "x.png" })
  H.truthy(a:valid())
  H.eq(a:tostring(), "x[terrain]")
  H.falsy(asset.new({}):valid())
  H.falsy(asset.new({ id = "x", kind = "invalid", source = "x.png" }):valid())
  H.falsy(asset.new({ id = "x", kind = kind.Terrain }):valid())
end)

H.test("registry register get lookup", function()
  local r = registry.new()
  H.truthy(r:register(asset.new({ id = "mountain", kind = kind.Terrain, source = "mountains.png" })))
  local got, ok = r:get("mountain")
  H.truthy(ok)
  H.eq(got.source, "mountains.png")
  local _, err = r:lookup("ghost")
  H.truthy(err)
  local lk, lerr = r:lookup("mountain")
  H.falsy(lerr)
  H.eq(lk.id, "mountain")
end)

H.test("registry rejects invalid and duplicate", function()
  local r = registry.new()
  local ok, err = r:register(asset.new({ id = "", kind = kind.Terrain, source = "x.png" }))
  H.falsy(ok)
  H.truthy(err)
  H.truthy(r:register(asset.new({ id = "dup", kind = kind.Region, source = "d.png" })))
  local ok2, err2 = r:register(asset.new({ id = "dup", kind = kind.Region, source = "d.png" }))
  H.falsy(ok2)
  H.truthy(err2)
  H.truthy(r:register_all({}))
end)

H.test("registry by kind and kinds", function()
  local r = registry.new()
  r:register(asset.new({ id = "a1", kind = kind.Terrain, source = "a.png" }))
  r:register(asset.new({ id = "a2", kind = kind.Terrain, source = "b.png" }))
  r:register(asset.new({ id = "b1", kind = kind.Region, source = "c.png" }))
  r:register(asset.new({ id = "p", kind = kind.Prop, source = "p.png" }))
  local terrain = r:by_kind(kind.Terrain)
  H.eq(#terrain, 2)
  H.eq(terrain[1].id, "a1")
  H.eq(terrain[2].id, "a2")
  H.eq(#r:by_kind(kind.UI), 0)
  local kinds = r:kinds()
  H.eq(#kinds, 3)
  H.eq(kinds[1], kind.Region)
  H.eq(kinds[2], kind.Terrain)
  H.eq(kinds[3], kind.Prop)
  H.eq(#registry.new():kinds(), 0)
end)

H.test("registry remove count", function()
  local r = registry.new()
  r:register(asset.new({ id = "rm", kind = kind.Layer, source = "z.png" }))
  H.truthy(r:remove("rm"))
  H.falsy(r:get("rm"))
  H.falsy(r:remove("rm"))
  local list = {
    asset.new({ id = "1", kind = kind.Beast, source = "b.png" }),
    asset.new({ id = "2", kind = kind.NPC, source = "n.png" }),
    asset.new({ id = "3", kind = kind.Character, source = "c.png" }),
  }
  H.truthy(r:register_all(list))
  H.eq(r:count(), 3)
  local ok, err = r:register_all({
    asset.new({ id = "ok", kind = kind.Item, source = "a.png" }),
    asset.new({ id = "ok", kind = kind.Item, source = "b.png" }),
  })
  H.falsy(ok)
  H.truthy(err)
end)

H.test("cache put get miss", function()
  local c = cache.new(10, 0)
  c:put("a", 42, 100)
  local v, ok = c:get("a")
  H.truthy(ok)
  H.eq(v, 42)
  local _, ok2 = c:get("missing")
  H.falsy(ok2)
end)

H.test("cache lru eviction", function()
  local c = cache.new(2, 0)
  c:put("a", 1, 10)
  c:put("b", 2, 10)
  c:put("c", 3, 10)
  H.falsy(c:get("a"))
  c:get("b")
  c:put("d", 4, 10)
  H.truthy(c:get("b"))
  H.falsy(c:get("c"))
  H.truthy(c:get("d"))
end)

H.test("cache bytes eviction and zero unlimited", function()
  local c = cache.new(0, 200)
  c:put("a", 1, 100)
  c:put("b", 2, 100)
  c:put("c", 3, 100)
  H.falsy(c:get("a"))
  local u = cache.new(0, 0)
  for i = 1, 1000 do
    u:put("k" .. i, i, 1000)
  end
  H.eq(u:size(), 1000)
end)

H.test("cache drop clear overwrite stats", function()
  local c = cache.new(10, 0)
  c:put("x", 100, 50)
  H.eq(c:size(), 1)
  c:drop("x")
  H.falsy(c:get("x"))
  H.eq(c:size(), 0)
  c:drop("ghost")
  H.eq(c:size(), 0)

  c:put("k", 1, 10)
  c:put("k", 99, 10)
  local v, ok = c:get("k")
  H.truthy(ok)
  H.eq(v, 99)
  H.eq(c:size(), 1)

  local s = cache.new(5, 0)
  s:put("a", 1, 10)
  s:get("a")
  s:get("miss")
  s:get("a")
  local st = s:stats()
  H.eq(st.hits, 2)
  H.eq(st.misses, 1)
  H.eq(st.inserts, 1)
  H.eq(st.bytes, 10)

  local e = cache.new(1, 0)
  e:put("a", 1, 10)
  e:put("b", 2, 20)
  local est = e:stats()
  H.eq(est.evictions, 1)
  H.eq(est.bytes, 20)

  local lru = cache.new(2, 0)
  lru:put("a", 1, 10)
  lru:put("b", 2, 10)
  lru:get("a")
  lru:put("c", 3, 10)
  H.truthy(lru:get("a"))
  H.falsy(lru:get("b"))

  local cl = cache.new(10, 0)
  cl:put("a", 1, 10)
  cl:put("b", 2, 20)
  cl:clear()
  H.eq(cl:size(), 0)
  H.eq(cl:stats().entries, 0)
end)

local function mem_fs(files)
  return function(path)
    if files[path] == nil then
      return nil, "no such file"
    end
    return files[path]
  end
end

H.test("manifest read and build", function()
  local data = '{"version":1,"assets":[{"id":"sky","kind":"layer","source":"sky.png"},{"id":"mountain","kind":"terrain","source":"mountain.png"}]}'
  local m, err = manifest.read(mem_fs({ ["manifest.json"] = data }), "manifest.json")
  H.falsy(err)
  H.eq(m.version, 1)
  H.eq(#m.assets, 2)
  H.eq(m.assets[1].id, "sky")
  H.eq(m.assets[2].id, "mountain")

  local _, cerr = manifest.read(mem_fs({}), "nope.json")
  H.truthy(cerr)
  local _, jerr = manifest.read(mem_fs({ ["bad.json"] = "not json" }), "bad.json")
  H.truthy(jerr)
end)

H.test("manifest build registry", function()
  local m = manifest.new({
    version = 1,
    assets = {
      { id = "a", kind = kind.Terrain, source = "a.png" },
      { id = "b", kind = kind.Region, source = "b.png" },
    },
  })
  local r, err = m:build_registry()
  H.falsy(err)
  H.eq(r:count(), 2)
  H.truthy(r:get("a"))
  H.truthy(r:get("b"))

  local dup = manifest.new({
    version = 1,
    assets = {
      { id = "dup", kind = kind.Prop, source = "x.png" },
      { id = "dup", kind = kind.Prop, source = "y.png" },
    },
  })
  local _, derr = dup:build_registry()
  H.truthy(derr)

  local empty, eerr = manifest.new({ version = 1 }):build_registry()
  H.falsy(eerr)
  H.eq(empty:count(), 0)
end)

H.test("manifest round trip", function()
  local m = manifest.new({
    version = 2,
    assets = {
      { id = "round", kind = kind.Character, source = "hero.png", anchor_x = 0.5, anchor_y = 0.5, frames = 8, tags = { "walk", "idle" } },
    },
  })
  local data = json.encode({
    version = m.version,
    assets = {
      { id = "round", kind = kind.Character, source = "hero.png", anchor_x = 0.5, anchor_y = 0.5, frames = 8, tags = { "walk", "idle" } },
    },
  })
  local got, err = manifest.read(mem_fs({ ["m.json"] = data }), "m.json")
  H.falsy(err)
  H.eq(got.version, 2)
  local a = got.assets[1]
  H.eq(a.id, "round")
  H.eq(a.kind, kind.Character)
  H.eq(a.frames, 8)
  H.eq(#a.tags, 2)
  H.eq(a.tags[1], "walk")
  H.eq(a.tags[2], "idle")
  H.near(a.anchor_x, 0.5)
  H.near(a.anchor_y, 0.5)
end)

H.test("loader valid missing invalid decode error", function()
  local l = loader.new("", nil, {
    read = function(_) return "bytes" end,
    decode = function() return solid(6, 4, 200, 0, 0, 255) end,
  })
  local img, err = l:load(asset.new({ id = "red", kind = kind.Terrain, source = "red.png" }))
  H.falsy(err)
  H.eq(img.width, 6)
  H.eq(img.height, 4)
  local r, g, b, a = img:get(0, 0)
  H.eq(r, 200)
  H.eq(g, 0)
  H.eq(b, 0)
  H.eq(a, 255)

  local miss = loader.new("", nil, {
    read = function() return nil, "no such file" end,
  })
  local _, merr = miss:load(asset.new({ id = "gone", kind = kind.Layer, source = "missing.png" }))
  H.truthy(merr)

  local bad = loader.new("", nil, { read = function() return "x" end })
  local _, berr = bad:load(asset.new({}))
  H.truthy(berr)

  local dec = loader.new("", nil, {
    read = function() return "not-image" end,
    decode = function() return nil, "bad" end,
  })
  local _, derr = dec:load(asset.new({ id = "bad", kind = kind.Terrain, source = "bad.png" }))
  H.truthy(derr)

  local nodec = loader.new("", nil, { read = function() return "x" end })
  nodec.decode = nil
  local _, nerr = nodec:load(asset.new({ id = "n", kind = kind.Terrain, source = "n.png" }))
  H.truthy(nerr)
end)

H.test("pipeline acquire caches", function()
  local reg = registry.new()
  reg:register(asset.new({ id = "item_a", kind = kind.Prop, source = "a.png" }))
  local cl = counting_loader(2, 2)
  local p = pipeline.new(reg, cl, cache.new(10, 0), nil)
  local v1, err = p:acquire("item_a")
  H.falsy(err)
  H.truthy(v1)
  local v2 = p:acquire("item_a")
  H.eq(v1, v2)
  H.eq(cl.calls, 1)
end)

H.test("pipeline unknown invalidate flush stats", function()
  local p = pipeline.new(registry.new(), counting_loader(), cache.new(10, 0), nil)
  local _, err = p:acquire("does_not_exist")
  H.truthy(err)

  local reg = registry.new()
  reg:register(asset.new({ id = "b", kind = kind.Beast, source = "b.png" }))
  local cl = counting_loader(3, 3)
  local c = cache.new(10, 0)
  local p2 = pipeline.new(reg, cl, c, nil)
  p2:acquire("b")
  p2:invalidate("b")
  H.eq(c:size(), 0)
  p2:acquire("b")
  H.eq(cl.calls, 2)

  p2:acquire("b")
  p2:flush()
  H.eq(c:size(), 0)

  local reg2 = registry.new()
  reg2:register(asset.new({ id = "d", kind = kind.Effect, source = "d.png" }))
  local cl2 = counting_loader(2, 2)
  local p3 = pipeline.new(reg2, cl2, cache.new(10, 0), nil)
  p3:acquire("d")
  p3:acquire("d")
  local st = p3:stats()
  H.eq(st.hits, 1)
  H.eq(st.misses, 1)
  H.eq(st.inserts, 1)

  local reg3 = registry.new()
  reg3:register(asset.new({ id = "r", kind = kind.Layer, source = "r.png" }))
  local p4 = pipeline.new(reg3, counting_loader(), cache.new(10, 0), nil)
  H.eq(p4:get_registry():count(), 1)
end)