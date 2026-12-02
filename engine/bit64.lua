





local bit64 = {}

local TWO16 = 65536
local TWO32 = 4294967296

bit64.TWO32 = TWO32

local function u32(n)
  return n % TWO32
end


local function mul32(a, b)
  local al = a % TWO16
  local ah = (a - al) / TWO16
  local bl = b % TWO16
  local bh = (b - bl) / TWO16
  local ll = al * bl
  local lh = al * bh
  local hl = ah * bl
  local hh = ah * bh
  local mid = lh + hl
  local lo = ll + (mid % TWO16) * TWO16
  local hi = hh + math.floor(mid / TWO16) + math.floor(lo / TWO32)
  return lo % TWO32, hi % TWO32
end


local XOR_NIB = {}
for a = 0, 15 do
  XOR_NIB[a] = {}
  for b = 0, 15 do
    local value, place, x, y = 0, 1, a, b
    for _ = 1, 4 do
      local xb = x % 2
      local yb = y % 2
      if xb ~= yb then
        value = value + place
      end
      x = (x - xb) / 2
      y = (y - yb) / 2
      place = place * 2
    end
    XOR_NIB[a][b] = value
  end
end

local function xor32(a, b)
  local result, place = 0, 1
  for _ = 1, 8 do
    local an = a % 16
    local bn = b % 16
    result = result + XOR_NIB[an][bn] * place
    a = (a - an) / 16
    b = (b - bn) / 16
    place = place * 16
  end
  return result
end

bit64.xor32 = xor32

function bit64.from_parts(hi, lo)
  return { hi = u32(hi), lo = u32(lo) }
end

function bit64.from_number(n)
  local hi = math.floor(n / TWO32)
  local lo = n - hi * TWO32
  return { hi = u32(hi), lo = u32(lo) }
end

function bit64.to_number(a)
  return a.hi * TWO32 + a.lo
end

function bit64.zero()
  return { hi = 0, lo = 0 }
end

function bit64.is_zero(a)
  return a.hi == 0 and a.lo == 0
end

function bit64.copy(a)
  return { hi = a.hi, lo = a.lo }
end

function bit64.bxor(a, b)
  return { hi = xor32(a.hi, b.hi), lo = xor32(a.lo, b.lo) }
end

function bit64.add(a, b)
  local lo = a.lo + b.lo
  local carry = math.floor(lo / TWO32)
  lo = lo % TWO32
  local hi = (a.hi + b.hi + carry) % TWO32
  return { hi = hi, lo = lo }
end


function bit64.rshift(a, n)
  if n <= 0 then
    return bit64.copy(a)
  end
  if n >= 64 then
    return bit64.zero()
  end
  if n < 32 then
    local hi = math.floor(a.hi / 2 ^ n)
    local lo = (math.floor(a.lo / 2 ^ n) + (a.hi % 2 ^ n) * 2 ^ (32 - n)) % TWO32
    return { hi = hi, lo = lo }
  end
  return { hi = 0, lo = math.floor(a.hi / 2 ^ (n - 32)) }
end



function bit64.mul_wide(a, b)
  local p0lo, p0hi = mul32(a.lo, b.lo)
  local p1lo, p1hi = mul32(a.hi, b.lo)
  local p2lo, p2hi = mul32(a.lo, b.hi)
  local p3lo, p3hi = mul32(a.hi, b.hi)

  local w0 = p0lo

  local t1 = p0hi + p1lo + p2lo
  local w1 = t1 % TWO32
  local carry1 = math.floor(t1 / TWO32)

  local t2 = carry1 + p1hi + p2hi + p3lo
  local w2 = t2 % TWO32
  local carry2 = math.floor(t2 / TWO32)

  local w3 = (carry2 + p3hi) % TWO32

  return {
    hi = { hi = w3, lo = w2 },
    lo = { hi = w1, lo = w0 },
  }
end


function bit64.mul(a, b)
  return bit64.mul_wide(a, b).lo
end


function bit64.hex(a)
  return string.format("%08x%08x", a.hi, a.lo)
end

function bit64.from_hex(text)
  local hi = tonumber(text:sub(1, 8), 16)
  local lo = tonumber(text:sub(9, 16), 16)
  if not hi or not lo then
    return nil
  end
  return { hi = hi, lo = lo }
end

return bit64