-- Pure Lua JSON encoder & decoder (no external dependencies)
-- Part of tidebreak (GPL-3.0)

local json = {}

local escape_map = {
  ["\\"] = "\\\\",
  ['"']  = '\\"',
  ["\b"] = "\\b",
  ["\f"] = "\\f",
  ["\n"] = "\\n",
  ["\r"] = "\\r",
  ["\t"] = "\\t",
}

local function escape_str(s)
  return '"' .. s:gsub('[\\"\b\f\n\r\t]', escape_map) .. '"'
end

local function is_array(t)
  local count = 0
  local max_idx = 0
  for k, _ in pairs(t) do
    if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
      return false
    end
    count = count + 1
    if k > max_idx then max_idx = k end
  end
  return count == max_idx
end

local function encode_val(v, seen)
  local tv = type(v)
  if tv == "nil" then
    return "null"
  elseif tv == "boolean" then
    return v and "true" or "false"
  elseif tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then
      return "null"
    end
    if math.type and math.type(v) == "integer" then
      return string.format("%d", v)
    end
    return string.format("%.14g", v)
  elseif tv == "string" then
    return escape_str(v)
  elseif tv == "table" then
    if seen[v] then
      error("Cannot encode circular table reference to JSON")
    end
    seen[v] = true
    local parts = {}
    if is_array(v) then
      for i = 1, #v do
        parts[i] = encode_val(v[i], seen)
      end
      seen[v] = nil
      return "[" .. table.concat(parts, ",") .. "]"
    else
      local keys = {}
      for k in pairs(v) do
        if type(k) == "string" or type(k) == "number" then
          keys[#keys + 1] = k
        end
      end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      for i = 1, #keys do
        local k = keys[i]
        parts[i] = escape_str(tostring(k)) .. ":" .. encode_val(v[k], seen)
      end
      seen[v] = nil
      return "{" .. table.concat(parts, ",") .. "}"
    end
  end
  error("Unsupported JSON value type: " .. tv)
end

function json.encode(value)
  return encode_val(value, {})
end

-- Decoder
local function skip_ws(str, pos)
  local _, e = str:find("^[ \t\r\n]*", pos)
  return e + 1
end

local decode_val

local function decode_str(str, pos)
  pos = pos + 1 -- skip opening quote
  local out = {}
  local len = #str
  while pos <= len do
    local c = str:sub(pos, pos)
    if c == '"' then
      return table.concat(out), pos + 1
    elseif c == "\\" then
      pos = pos + 1
      local esc = str:sub(pos, pos)
      if esc == '"' or esc == "\\" or esc == "/" then
        out[#out + 1] = esc
      elseif esc == "b" then out[#out + 1] = "\b"
      elseif esc == "f" then out[#out + 1] = "\f"
      elseif esc == "n" then out[#out + 1] = "\n"
      elseif esc == "r" then out[#out + 1] = "\r"
      elseif esc == "t" then out[#out + 1] = "\t"
      elseif esc == "u" then
        local hex = str:sub(pos + 1, pos + 4)
        local code = tonumber(hex, 16)
        if not code then
          error("Invalid \\u escape at position " .. pos)
        end
        if utf8 and utf8.char then
          out[#out + 1] = utf8.char(code)
        else
          out[#out + 1] = string.char(code % 256)
        end
        pos = pos + 4
      else
        error("Invalid escape sequence '\\" .. esc .. "' at position " .. pos)
      end
    else
      out[#out + 1] = c
    end
    pos = pos + 1
  end
  error("Unterminated string literal in JSON")
end

local function decode_num(str, pos)
  local s, e = str:find("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
  if not s then
    error("Invalid number at position " .. pos)
  end
  local n = tonumber(str:sub(s, e))
  if not n then
    error("Failed to parse number at position " .. pos)
  end
  return n, e + 1
end

local function decode_array(str, pos)
  pos = skip_ws(str, pos + 1)
  local arr = {}
  if str:sub(pos, pos) == "]" then
    return arr, pos + 1
  end
  while true do
    local val
    val, pos = decode_val(str, pos)
    arr[#arr + 1] = val
    pos = skip_ws(str, pos)
    local c = str:sub(pos, pos)
    if c == "]" then
      return arr, pos + 1
    elseif c ~= "," then
      error("Expected ',' or ']' in array at position " .. pos)
    end
    pos = skip_ws(str, pos + 1)
  end
end

local function decode_object(str, pos)
  pos = skip_ws(str, pos + 1)
  local obj = {}
  if str:sub(pos, pos) == "}" then
    return obj, pos + 1
  end
  while true do
    if str:sub(pos, pos) ~= '"' then
      error("Expected string key in object at position " .. pos)
    end
    local key
    key, pos = decode_str(str, pos)
    pos = skip_ws(str, pos)
    if str:sub(pos, pos) ~= ":" then
      error("Expected ':' after object key at position " .. pos)
    end
    pos = skip_ws(str, pos + 1)
    local val
    val, pos = decode_val(str, pos)
    obj[key] = val
    pos = skip_ws(str, pos)
    local c = str:sub(pos, pos)
    if c == "}" then
      return obj, pos + 1
    elseif c ~= "," then
      error("Expected ',' or '}' in object at position " .. pos)
    end
    pos = skip_ws(str, pos + 1)
  end
end

decode_val = function(str, pos)
  pos = skip_ws(str, pos)
  local c = str:sub(pos, pos)
  if c == '"' then return decode_str(str, pos)
  elseif c == "{" then return decode_object(str, pos)
  elseif c == "[" then return decode_array(str, pos)
  elseif c == "t" then
    if str:sub(pos, pos + 3) == "true" then return true, pos + 4 end
  elseif c == "f" then
    if str:sub(pos, pos + 4) == "false" then return false, pos + 5 end
  elseif c == "n" then
    if str:sub(pos, pos + 3) == "null" then return nil, pos + 4 end
  elseif c == "-" or (c >= "0" and c <= "9") then
    return decode_num(str, pos)
  end
  error("Unexpected character '" .. c .. "' at position " .. pos)
end

function json.decode(str)
  if type(str) ~= "string" then
    return nil, "JSON input must be a string"
  end
  local ok, res, pos = pcall(decode_val, str, 1)
  if not ok then
    return nil, tostring(res)
  end
  pos = skip_ws(str, pos)
  if pos <= #str then
    return nil, "Trailing characters after JSON value at position " .. pos
  end
  return res, nil
end

return json
