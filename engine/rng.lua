local bit64 = require("engine.bit64")

local M = {}

local TWO32 = bit64.TWO32
local GOLDEN = bit64.from_parts(0x9E3779B9, 0x7F4A7C15)

local MUL_LO = bit64.from_parts(0x4385DF64, 0x9FCCF645)
local MUL_HI = bit64.from_parts(0x2360ED05, 0x1FC65DA4)
local INC_LO = bit64.from_parts(0x14057B7E, 0xF767814F)
local INC_HI = bit64.from_parts(0x5851F42D, 0x4C957F2D)
local CHEAP_MUL = bit64.from_parts(0xDA942042, 0xE4DD58B5)

local TWO53 = 9007199254740992
local TWO21 = 2097152

local Source = {}
Source.__index = Source

function Source.new(seed)
  local s = setmetatable({}, Source)
  s.seed1 = seed or 0
  s.seed2 = bit64.add(bit64.mul(bit64.from_number(s.seed1), GOLDEN), bit64.from_number(1))
  s:_rebuild()
  return s
end

function Source:_rebuild()
  self.pcg = { hi = bit64.from_number(self.seed1), lo = bit64.copy(self.seed2) }
end

function Source:_next()
  local p = self.pcg
  local prod = bit64.mul_wide(p.lo, MUL_LO)
  local hi = prod.hi
  local lo = prod.lo
  hi = bit64.add(hi, bit64.add(bit64.mul(p.hi, MUL_LO), bit64.mul(p.lo, MUL_HI)))
  local lo_sum = lo.lo + INC_LO.lo
  local carry = math.floor(lo_sum / TWO32)
  lo_sum = lo_sum % TWO32
  local hi_add = lo.hi + INC_LO.hi + carry
  local carry_out = math.floor(hi_add / TWO32)
  lo = { hi = hi_add % TWO32, lo = lo_sum }
  hi = bit64.add(hi, bit64.add(INC_HI, bit64.from_number(carry_out)))
  p.hi = hi
  p.lo = lo
  return hi, lo
end

function Source:_draw()
  local hi, lo = self:_next()
  hi = bit64.bxor(hi, bit64.rshift(hi, 32))
  hi = bit64.mul(hi, CHEAP_MUL)
  hi = bit64.bxor(hi, bit64.rshift(hi, 48))
  local multiplier = { hi = lo.hi, lo = lo.lo % 2 == 0 and lo.lo + 1 or lo.lo }
  hi = bit64.mul(hi, multiplier)
  return hi
end

function Source:uint64()
  return bit64.to_number(self:_draw())
end

function Source:float64()
  local value = self:_draw()
  local low53 = value.lo + (value.hi % TWO21) * TWO32
  return low53 / TWO53
end

local function pow2mod(n, bits)
  local r = 1 % n
  for _ = 1, bits do
    r = (r * 2) % n
  end
  return r
end

local MAX_UINT32 = 4294967295

local function is_pow2(n)
  while n % 2 == 0 and n > 1 do
    n = n / 2
  end
  return n == 1
end

function Source:intn(n)
  if type(n) ~= "number" or n ~= math.floor(n) or n <= 0 then
    error("rng: Intn requires a positive integer, got " .. tostring(n), 2)
  end
  if is_pow2(n) and n <= MAX_UINT32 then

    return self:_draw().lo % n
  end

  local function draw()
    return bit64.mul_wide(self:_draw(), bit64.from_number(n))
  end
  local prod = draw()
  local lo = prod.lo
  if lo.hi == 0 and lo.lo < n then
    local thresh = pow2mod(n, 64)
    while lo.hi == 0 and lo.lo < thresh do
      prod = draw()
      lo = prod.lo
    end
  end
  return bit64.to_number(prod.hi)
end

function Source:seed()
  return self.seed1
end

function Source:reset()
  self:_rebuild()
  return self
end

local function word_bytes(a)
  return string.char(
    math.floor(a.hi / 16777216) % 256,
    math.floor(a.hi / 65536) % 256,
    math.floor(a.hi / 256) % 256,
    a.hi % 256,
    math.floor(a.lo / 16777216) % 256,
    math.floor(a.lo / 65536) % 256,
    math.floor(a.lo / 256) % 256,
    a.lo % 256
  )
end

local function bytes_word(data, offset)
  local b1, b2, b3, b4, b5, b6, b7, b8 = data:byte(offset, offset + 7)
  local hi = b1 * 16777216 + b2 * 65536 + b3 * 256 + b4
  local lo = b5 * 16777216 + b6 * 65536 + b7 * 256 + b8
  return { hi = hi, lo = lo }
end

function Source:save()
  local p = self.pcg
  return "pcg:" .. word_bytes(p.hi) .. word_bytes(p.lo)
end

function Source:restore(data)
  if type(data) ~= "string" or #data ~= 20 or data:sub(1, 4) ~= "pcg:" then
    return nil, "rng: invalid saved state"
  end
  self.pcg = { hi = bytes_word(data, 5), lo = bytes_word(data, 13) }
  return self
end

function M.new(seed)
  return Source.new(seed or 0)
end

return M