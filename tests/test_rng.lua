local H = require("tests.harness")
local bit64 = require("engine.bit64")
local rng = require("engine.rng")

local function hex(s)
  return (s:gsub(".", function(c)
    return string.format("%02x", string.byte(c))
  end))
end

local U64 = {
  [7] = "5119e205bba4b51a 4ca39d3bbde4f98b 47074f7036b6dc81 52756faf79f22cd2 "
    .. "62a6da9667e6c027 4ab327f6a8bd36e7 3966ba382d97af4b e0294fc576b7c9a3",
  [8] = "2355d91da9c609be ec1f9a147d4a2e4f 1ea7148534bf5f9d e1e72965e843316b "
    .. "8258b6e7c6fe11c0 1abb698b225fa316 36656e08fde19ca5 fc3b1780745d0d4b",
  [42] = "f34d5d652c6d5411 d3de3c557acf64b9 f7d3f8ac8c78511a 44dd5238a92099c4 "
    .. "c03bb6231cadcf2f 2b162e82745e2fe3 1f8155c9b5807011 eaa22131d4004981",
}

local function draws(source, count)
  local out = {}
  for i = 1, count do
    out[i] = bit64.hex(source:_draw())
  end
  return table.concat(out, " ")
end

H.test("bit64 arithmetic matches known values", function()
  local a = bit64.mul_wide(bit64.from_hex("ffffffffffffffff"), bit64.from_hex("ffffffffffffffff"))
  H.eq(bit64.hex(a.lo), "0000000000000001")
  H.eq(bit64.hex(a.hi), "fffffffffffffffe")
  H.eq(bit64.hex(bit64.add(bit64.from_hex("00000000ffffffff"), bit64.from_hex("0000000000000001"))), "0000000100000000")
  H.eq(bit64.hex(bit64.rshift(bit64.from_hex("0000000000000001"), 1)), "0000000000000000")
  H.eq(bit64.hex(bit64.rshift(bit64.from_hex("8000000000000000"), 32)), "0000000080000000")
  H.eq(bit64.hex(bit64.bxor(bit64.from_hex("0f0f0f0ff0f0f0f0"), bit64.from_hex("00ff00ff00ff00ff"))), "0ff00ff0f00ff00f")
end)

for _, seed in ipairs({ 7, 8, 42 }) do
  H.test(string.format("rng Uint64 seed=%d matches Go", seed), function()
    local source = rng.new(seed)
    H.eq(draws(source, 8), U64[seed])
  end)
end

H.test("rng Float64 seed=7 matches Go", function()
  local source = rng.new(7)
  local want = { 0.80884062432383819, 0.11294352616077796, 0.22844706236254819, 0.66988347833230422, 0.21418304723011239 }
  for i = 1, #want do
    H.near(source:float64(), want[i], 1e-15, "float draw " .. i)
  end
end)

H.test("rng Intn seed=7 n=100 matches Go", function()
  local source = rng.new(7)
  local want = { 31, 29, 27, 32, 38, 29, 22, 87 }
  for i = 1, #want do
    H.eq(source:intn(100), want[i], "Intn(100) draw " .. i)
  end
end)

H.test("rng Intn seed=7 n=64 matches Go", function()
  local source = rng.new(7)
  local want = { 26, 11, 1, 18, 39, 39, 11, 35 }
  for i = 1, #want do
    H.eq(source:intn(64), want[i], "Intn(64) draw " .. i)
  end
end)

H.test("rng Save matches Go PCG MarshalBinary", function()
  local source = rng.new(7)
  for _ = 1, 16 do
    source:_draw()
  end
  H.eq(hex(source:save()), "7063673aea44daeacf643f84c49ab2ee862260a4")
end)

H.test("rng Restore resumes the stream", function()
  local source = rng.new(7)
  for _ = 1, 16 do
    source:_draw()
  end
  local saved = source:save()

  local restored = rng.new(0)
  H.truthy(restored:restore(saved))
  H.eq(bit64.hex(restored:_draw()), bit64.hex(source:_draw()))
end)

H.test("rng Restore rejects malformed input", function()
  local source = rng.new(1)
  H.falsy(source:restore("nope"))
  H.falsy(source:restore("pcg:short"))
end)

return H