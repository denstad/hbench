local function mix64(x)
  x = x + 0x9E3779B97F4A7C15
  x = (x ~ (x >> 30)) * 0xBF58476D1CE4E5B9
  x = (x ~ (x >> 27)) * 0x94D049BB133111EB
  return x ~ (x >> 31)
end

local function hm_new(cap)
  return {
    keys = table.create(cap),
    vals = table.create(cap),
    states = table.create(cap),
    cap = cap,
    count = 0,
    used = 0,
  }
end

local hm_put

local function hm_rehash(m, new_cap)
  local ok = m.keys
  local ov = m.vals
  local os = m.states
  local ocap = m.cap

  m.keys = table.create(new_cap)
  m.vals = table.create(new_cap)
  m.states = table.create(new_cap)
  m.cap = new_cap
  m.count = 0
  m.used = 0

  for i = 1, ocap do
    if os[i] == 1 then
      hm_put(m, ok[i], ov[i])
    end
  end
end

hm_put = function(m, key, val)
  if (m.used + 1) * 10 >= m.cap * 7 then
    local next_cap = (m.count * 2 < m.cap) and m.cap or (m.cap * 2)
    hm_rehash(m, next_cap)
  end
  local keys = m.keys
  local vals = m.vals
  local states = m.states
  local mask = m.cap - 1
  local idx = (mix64(key) & mask) + 1
  local first_tomb = 0
  while true do
    local st = states[idx]
    if not st then
      local target = (first_tomb ~= 0) and first_tomb or idx
      if first_tomb == 0 then
        m.used = m.used + 1
      end
      keys[target] = key
      vals[target] = val
      states[target] = 1
      m.count = m.count + 1
      return
    end
    if st == 1 and keys[idx] == key then
      vals[idx] = val
      return
    end
    if st == 2 and first_tomb == 0 then
      first_tomb = idx
    end
    idx = (idx & mask) + 1
  end
end

local function hm_get(m, key)
  local keys = m.keys
  local states = m.states
  local mask = m.cap - 1
  local idx = (mix64(key) & mask) + 1
  while true do
    local st = states[idx]
    if not st then
      return false, 0
    end
    if st == 1 and keys[idx] == key then
      return true, m.vals[idx]
    end
    idx = (idx & mask) + 1
  end
end

local function hm_del(m, key)
  local keys = m.keys
  local states = m.states
  local mask = m.cap - 1
  local idx = (mix64(key) & mask) + 1
  while true do
    local st = states[idx]
    if not st then
      return false
    end
    if st == 1 and keys[idx] == key then
      states[idx] = 2
      m.count = m.count - 1
      return true
    end
    idx = (idx & mask) + 1
  end
end

local m = hm_new(16)

for i = 0, 1499999 do
  hm_put(m, mix64(i + 1), i * 3 + 7)
end
for i = 0, 499999 do
  hm_del(m, mix64(i + 1))
end
for i = 1500000, 1999999 do
  hm_put(m, mix64(i + 1), i * 3 + 7)
end

local found = 0
local vsum = 0
for i = 0, 1999999 do
  local ok, v = hm_get(m, mix64(i + 1))
  if ok then
    found = found + 1
    vsum = vsum + v
  end
end

io.write(string.format("RESULT=%u:%u:%u\n", m.count, found, vsum))
