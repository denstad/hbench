local byte = string.byte
local format = string.format
local concat = table.concat

local count = 100000
local parts = table.create(count + 2)
parts[1] = "["
for i = 0, count - 1 do
  local prefix = (i > 0) and ',{"id":' or '{"id":'
  local active = (i % 3 ~= 0) and ',"active":true,"score":' or ',"active":false,"score":'
  local tag1 = ((i & 1) == 0) and ',"tags":["alpha",' or ',"tags":["gamma",'
  local tag2 = ((i & 2) == 0) and '"beta"],"meta":{"x":' or '"delta"],"meta":{"x":'
  parts[i + 2] = format(
    "%s%d%s%d.%02d%s%s%d,\"y\":%d}}",
    prefix,
    i,
    active,
    (i * 17) % 1000,
    (i * 31) % 100,
    tag1,
    tag2,
    (i * 13) % 500,
    -((i * 7) % 500)
  )
end
parts[count + 2] = "]"
local buf = concat(parts)
parts = nil

local len = #buf
local pos = 1
local obj_count = 0
local str_bytes = 0
local int_sum = 0
local dec_sum = 0
local true_count = 0

local function skip_ws()
  while pos <= len do
    local c = byte(buf, pos)
    if c == 32 or c == 10 or c == 13 or c == 9 then
      pos = pos + 1
    else
      break
    end
  end
end

local function parse_string()
  pos = pos + 1
  while pos <= len do
    local c = byte(buf, pos)
    pos = pos + 1
    if c == 34 then
      return
    end
    if c == 92 and pos <= len then
      pos = pos + 1
      str_bytes = str_bytes + 1
    else
      str_bytes = str_bytes + 1
    end
  end
end

local parse_value

local function parse_object()
  obj_count = obj_count + 1
  pos = pos + 1
  skip_ws()
  if pos <= len and byte(buf, pos) == 125 then
    pos = pos + 1
    return
  end
  while pos <= len do
    skip_ws()
    parse_string()
    skip_ws()
    if pos <= len and byte(buf, pos) == 58 then
      pos = pos + 1
    end
    parse_value()
    skip_ws()
    if pos <= len then
      local c = byte(buf, pos)
      if c == 44 then
        pos = pos + 1
      elseif c == 125 then
        pos = pos + 1
        return
      else
        return
      end
    end
  end
end

local function parse_array()
  pos = pos + 1
  skip_ws()
  if pos <= len and byte(buf, pos) == 93 then
    pos = pos + 1
    return
  end
  while pos <= len do
    parse_value()
    skip_ws()
    if pos <= len then
      local c = byte(buf, pos)
      if c == 44 then
        pos = pos + 1
      elseif c == 93 then
        pos = pos + 1
        return
      else
        return
      end
    end
  end
end

local function parse_number()
  local sign = 1
  if pos <= len and byte(buf, pos) == 45 then
    sign = -1
    pos = pos + 1
  end
  local iv = 0
  while pos <= len do
    local c = byte(buf, pos)
    if c >= 48 and c <= 57 then
      iv = iv * 10 + (c - 48)
      pos = pos + 1
    else
      break
    end
  end
  if pos <= len and byte(buf, pos) == 46 then
    pos = pos + 1
    local frac = 0
    local digits = 0
    while pos <= len do
      local c = byte(buf, pos)
      if c >= 48 and c <= 57 then
        if digits < 2 then
          frac = frac * 10 + (c - 48)
          digits = digits + 1
        end
        pos = pos + 1
      else
        break
      end
    end
    while digits < 2 do
      frac = frac * 10
      digits = digits + 1
    end
    dec_sum = dec_sum + sign * (iv * 100 + frac)
  else
    int_sum = int_sum + sign * iv
  end
end

parse_value = function()
  skip_ws()
  if pos > len then
    return
  end
  local c = byte(buf, pos)
  if c == 123 then
    parse_object()
  elseif c == 91 then
    parse_array()
  elseif c == 34 then
    parse_string()
  elseif c == 116 then
    true_count = true_count + 1
    pos = pos + 4
  elseif c == 102 then
    pos = pos + 5
  elseif c == 110 then
    pos = pos + 4
  else
    parse_number()
  end
end

parse_value()

io.write(format("RESULT=%d:%d:%d:%d:%d\n", obj_count, str_bytes, int_sum, dec_sum, true_count))
