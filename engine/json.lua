






local M = {}


local marks = setmetatable({}, { __mode = "k" })

function M.obj(t)
  marks[t] = "object"
  return t
end

function M.arr(t)
  marks[t] = "array"
  return t
end

function M.mark(t)
  return marks[t]
end

local ESCAPES = {
  ['"'] = '\\"',
  ["\\"] = "\\\\",
  ["\b"] = "\\b",
  ["\f"] = "\\f",
  ["\n"] = "\\n",
  ["\r"] = "\\r",
  ["\t"] = "\\t",
}

local function encode_string(s)
  return '"' .. s:gsub('[%z\1-\31\\"]', function(c)
    return ESCAPES[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function format_number(v)
  if v ~= v or v == math.huge or v == -math.huge then
    error("json: cannot encode non-finite number")
  end
  if v == math.floor(v) and math.abs(v) < 9007199254740992 then
    return string.format("%.0f", v)
  end
  local short = string.format("%.15g", v)
  if tonumber(short) == v then
    return short
  end
  return string.format("%.17g", v)
end

local function is_array(t)
  local mark = marks[t]
  if mark then
    return mark == "array"
  end
  local n = #t
  if n == 0 then
    return next(t) == nil
  end
  for k in pairs(t) do
    if type(k) ~= "number" or k ~= math.floor(k) or k < 1 or k > n then
      return false
    end
  end
  return true
end

local encode_value

local function encode_table(t, seen)
  if seen[t] then
    error("json: cannot encode cyclic table")
  end
  seen[t] = true
  local parts = {}
  if is_array(t) then
    for i = 1, #t do
      parts[i] = encode_value(t[i], seen)
    end
    seen[t] = nil
    return "[" .. table.concat(parts, ",") .. "]"
  end
  local keys = {}
  for k in pairs(t) do
    if type(k) == "string" or type(k) == "number" then
      keys[#keys + 1] = k
    else
      error("json: object keys must be strings or numbers")
    end
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  for i = 1, #keys do
    local key = keys[i]
    parts[i] = encode_string(tostring(key)) .. ":" .. encode_value(t[key], seen)
  end
  seen[t] = nil
  return "{" .. table.concat(parts, ",") .. "}"
end

encode_value = function(v, seen)
  local t = type(v)
  if v == nil then
    return "null"
  elseif t == "boolean" then
    return v and "true" or "false"
  elseif t == "number" then
    return format_number(v)
  elseif t == "string" then
    return encode_string(v)
  elseif t == "table" then
    return encode_table(v, seen)
  end
  error("json: cannot encode value of type " .. t)
end

function M.encode(value)
  return encode_value(value, {})
end




local Parser = {}
Parser.__index = Parser

local function decode_error(self, message)
  error(string.format("json: %s at byte %d", message, self.pos), 0)
end

function Parser:skip_ws()
  local _, finish = self.text:find("[ \t\r\n]*", self.pos)
  self.pos = finish + 1
end

function Parser:parse_value()
  self:skip_ws()
  local c = self.text:sub(self.pos, self.pos)
  if c == "" then
    decode_error(self, "unexpected end of input")
  elseif c == "{" then
    return self:parse_object()
  elseif c == "[" then
    return self:parse_array()
  elseif c == '"' then
    return self:parse_string()
  elseif c == "t" then
    return self:parse_literal("true", true)
  elseif c == "f" then
    return self:parse_literal("false", false)
  elseif c == "n" then
    return self:parse_literal("null", M.null)
  elseif c == "-" or c:match("%d") then
    return self:parse_number()
  end
  decode_error(self, "unexpected character " .. string.format("%q", c))
end

function Parser:parse_literal(word, value)
  if self.text:sub(self.pos, self.pos + #word - 1) ~= word then
    decode_error(self, "invalid literal")
  end
  self.pos = self.pos + #word
  return value
end

function Parser:parse_number()
  local start = self.pos
  local _, finish = self.text:find("%-?%d+%.?%d*[eE]?[+-]?%d*", self.pos)
  if not finish or finish < start then
    decode_error(self, "invalid number")
  end
  local text = self.text:sub(start, finish)
  local number = tonumber(text)
  if not number then
    decode_error(self, "invalid number")
  end
  self.pos = finish + 1
  return number
end

local function utf8_encode(codepoint)
  if codepoint < 0x80 then
    return string.char(codepoint)
  elseif codepoint < 0x800 then
    return string.char(0xC0 + math.floor(codepoint / 64), 0x80 + codepoint % 64)
  elseif codepoint < 0x10000 then
    return string.char(
      0xE0 + math.floor(codepoint / 4096),
      0x80 + math.floor(codepoint / 64) % 64,
      0x80 + codepoint % 64
    )
  end
  return string.char(
    0xF0 + math.floor(codepoint / 262144),
    0x80 + math.floor(codepoint / 4096) % 64,
    0x80 + math.floor(codepoint / 64) % 64,
    0x80 + codepoint % 64
  )
end

function Parser:parse_string()
  self.pos = self.pos + 1
  local out = {}
  while true do
    local c = self.text:sub(self.pos, self.pos)
    if c == "" then
      decode_error(self, "unterminated string")
    elseif c == '"' then
      self.pos = self.pos + 1
      return table.concat(out)
    elseif c == "\\" then
      local esc = self.text:sub(self.pos + 1, self.pos + 1)
      if esc == "u" then
        local hex = self.text:sub(self.pos + 2, self.pos + 5)
        local code = tonumber(hex, 16)
        if not code then
          decode_error(self, "invalid unicode escape")
        end
        out[#out + 1] = utf8_encode(code)
        self.pos = self.pos + 6
      else
        local map = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
        if map[esc] == nil then
          decode_error(self, "invalid escape")
        end
        out[#out + 1] = map[esc]
        self.pos = self.pos + 2
      end
    else
      out[#out + 1] = c
      self.pos = self.pos + 1
    end
  end
end

function Parser:parse_array()
  self.pos = self.pos + 1
  local result = {}
  self:skip_ws()
  if self.text:sub(self.pos, self.pos) == "]" then
    self.pos = self.pos + 1
    return result
  end
  while true do
    result[#result + 1] = self:parse_value()
    self:skip_ws()
    local c = self.text:sub(self.pos, self.pos)
    if c == "," then
      self.pos = self.pos + 1
    elseif c == "]" then
      self.pos = self.pos + 1
      return result
    else
      decode_error(self, "expected ',' or ']'")
    end
  end
end

function Parser:parse_object()
  self.pos = self.pos + 1
  local result = {}
  self:skip_ws()
  if self.text:sub(self.pos, self.pos) == "}" then
    self.pos = self.pos + 1
    return result
  end
  while true do
    self:skip_ws()
    if self.text:sub(self.pos, self.pos) ~= '"' then
      decode_error(self, "expected object key")
    end
    local key = self:parse_string()
    self:skip_ws()
    if self.text:sub(self.pos, self.pos) ~= ":" then
      decode_error(self, "expected ':'")
    end
    self.pos = self.pos + 1
    result[key] = self:parse_value()
    self:skip_ws()
    local c = self.text:sub(self.pos, self.pos)
    if c == "," then
      self.pos = self.pos + 1
    elseif c == "}" then
      self.pos = self.pos + 1
      return result
    else
      decode_error(self, "expected ',' or '}'")
    end
  end
end

function M.decode(text)
  if type(text) ~= "string" then
    return nil, "json: input must be a string"
  end
  local parser = setmetatable({ text = text, pos = 1 }, Parser)
  local ok, value = pcall(parser.parse_value, parser)
  if not ok then
    return nil, value
  end
  parser:skip_ws()
  if parser.pos <= #parser.text then
    return nil, string.format("json: trailing data at byte %d", parser.pos)
  end
  return value
end

return M