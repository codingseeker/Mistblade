local H = require("tests.harness")
local json = require("engine.json")

H.test("json roundtrips scalars and strings with escapes", function()
  local text = json.encode({ name = 'a "quoted" \\ line\n', n = -3, f = 0.5, t = true, z = false })
  local decoded, err = json.decode(text)
  H.falsy(err)
  H.eq(decoded.name, 'a "quoted" \\ line\n')
  H.eq(decoded.n, -3)
  H.eq(decoded.f, 0.5)
  H.eq(decoded.t, true)
  H.eq(decoded.z, false)
end)

H.test("json distinguishes arrays from objects explicitly", function()
  local seq = json.arr({ "a", "b", "c" })
  H.eq(json.encode(seq), '["a","b","c"]')

  local map = json.obj({ [1] = "a", [2] = "b" })
  H.eq(json.encode(map), '{"1":"a","2":"b"}')

  local plain = { 10, 20 }
  H.eq(json.encode(plain), "[10,20]")
end)

H.test("json sorts object keys deterministically", function()
  H.eq(json.encode({ b = 1, a = 2, c = 3 }), '{"a":2,"b":1,"c":3}')
end)

H.test("json decodes nested structures", function()
  local decoded, err = json.decode([[{"list":[1,2,{"x":true}],"empty":{},"arr":[]}]])
  H.falsy(err)
  H.eq(decoded.list[3].x, true)
  H.deep(decoded.empty, {})
  H.deep(decoded.arr, {})
end)

H.test("json floats roundtrip without precision loss", function()
  for _, v in ipairs({ 0.1, 1 / 3, 3.14159265358979, 1e-9, 123456.789 }) do
    local decoded = json.decode(json.encode({ v = v }))
    H.eq(decoded.v, v)
  end
end)

H.test("json reports decode errors", function()
  H.falsy(json.decode("{not json"))
  H.falsy(json.decode('{"a":}'))
  H.falsy(json.decode("[1,2"))
end)

return H