





local M = {}

function M.color(r, g, b, a)
  return { R = r, G = g, B = b, A = a }
end

function M.equal(a, b)
  if a == nil or b == nil then
    return a == b
  end
  return a.R == b.R and a.G == b.G and a.B == b.B and a.A == b.A
end

return M