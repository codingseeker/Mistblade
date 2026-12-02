local H = {}

local tests = {}
local failures = {}
local assertions = 0

function H.test(name, fn)
  tests[#tests + 1] = { name = name, fn = fn }
end

local function fail(message, level)
  error(message, (level or 2) + 1)
end

function H.truthy(value, message)
  assertions = assertions + 1
  if not value then
    fail(message or ("expected truthy, got " .. tostring(value)))
  end
end

function H.falsy(value, message)
  assertions = assertions + 1
  if value then
    fail(message or ("expected falsy, got " .. tostring(value)))
  end
end

function H.eq(got, want, message)
  assertions = assertions + 1
  if got ~= want then
    fail((message or "values differ") .. string.format(": got %s, want %s", tostring(got), tostring(want)))
  end
end

function H.neq(got, unwanted, message)
  assertions = assertions + 1
  if got == unwanted then
    fail((message or "values should differ") .. ": got " .. tostring(got))
  end
end

function H.near(got, want, eps, message)
  assertions = assertions + 1
  eps = eps or 1e-9
  if type(got) ~= "number" or math.abs(got - want) > eps then
    fail((message or "numbers differ") .. string.format(": got %s, want %s", tostring(got), tostring(want)))
  end
end

function H.error_with(fn, sentinel, message)
  assertions = assertions + 1
  local ok, err = pcall(fn)
  if ok then
    fail((message or "expected an error") .. ", but call succeeded")
  end
  if sentinel ~= nil and err ~= sentinel then
    fail((message or "wrong error") .. string.format(": got %s, want %s", tostring(err), tostring(sentinel)))
  end
  return err
end

function H.deep_eq(a, b, path)
  path = path or ""
  if a == b then return true end
  if type(a) ~= type(b) then return false, path .. " (type " .. type(a) .. " vs " .. type(b) .. ")" end
  if type(a) ~= "table" then return false, path .. " (" .. tostring(a) .. " vs " .. tostring(b) .. ")" end
  for k, v in pairs(a) do
    local ok, why = H.deep_eq(v, b[k], path .. "." .. tostring(k))
    if not ok then return false, why end
  end
  for k in pairs(b) do
    if a[k] == nil then return false, path .. "." .. tostring(k) .. " missing" end
  end
  return true
end

function H.deep(a, b, message)
  assertions = assertions + 1
  local ok, why = H.deep_eq(a, b)
  if not ok then
    fail((message or "deep equality failed") .. ": " .. tostring(why))
  end
end

local function safe_string(s)
  if type(s) == "table" and s.__tostring then
    local ok, out = pcall(s.__tostring, s)
    if ok then return out end
  end
  return tostring(s)
end

function H.run(options)
  options = options or {}
  local filter = options.filter
  local passed, failed, matched = 0, 0, 0
  for _, case in ipairs(tests) do
    if not filter or case.name:find(filter, 1, true) then
      matched = matched + 1
      local ok, err = xpcall(case.fn, function(e)
        if type(e) == "table" then return e end
        return tostring(e) .. "\n" .. debug.traceback("", 2)
      end)
      if ok then
        passed = passed + 1
      else
        failed = failed + 1
        failures[#failures + 1] = { name = case.name, err = err }
        io.write(string.format("FAIL %s\n  %s\n", case.name, safe_string(err)))
      end
    end
  end
  if filter and matched == 0 then
    io.write(string.format("no test matched the filter %q\n", filter))
  end
  io.write(string.format("\n%d passed, %d failed, %d assertions\n", passed, failed, assertions))
  if filter and matched == 0 then
    return false
  end
  return failed == 0
end

function H.failures()
  return failures
end

return H