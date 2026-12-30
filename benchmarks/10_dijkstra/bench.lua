local NUM_NODES = 200000
local DEG = 6
local NUM_EDGES = NUM_NODES * DEG
local INF_DIST = 0x3fffffffffffffff

local REM_997 = ((0x4000000000000000 % 997) * 2) % 997
local REM_NODES = ((0x4000000000000000 % NUM_NODES) * 2) % NUM_NODES

local rng = 0x123456789abcdef0

local function splitmix64()
  rng = rng + 0x9e3779b97f4a7c15
  local z = rng
  z = (z ~ (z >> 30)) * 0xbf58476d1ce4e5b9
  z = (z ~ (z >> 27)) * 0x94d049bb133111eb
  return z ~ (z >> 31)
end

local function umod(x, m, rem)
  if x >= 0 then
    return x % m
  end
  return (((x & 0x7FFFFFFFFFFFFFFF) % m) + rem) % m
end

local to = table.create(NUM_EDGES)
local wt = table.create(NUM_EDGES)
local dist = table.create(NUM_NODES)

for u = 0, NUM_NODES - 1 do
  local base = u * DEG
  to[base + 1] = (u + 1 < NUM_NODES) and (u + 2) or 1
  wt[base + 1] = umod(splitmix64(), 997, REM_997) + 1
  for k = 2, DEG do
    local r1 = splitmix64()
    local r2 = splitmix64()
    to[base + k] = umod(r1, NUM_NODES, REM_NODES) + 1
    wt[base + k] = umod(r2, 997, REM_997) + 1
  end
end

local h_dist = table.create(1024)
local h_node = table.create(1024)
local hlen = 0

local function heap_push(d, node)
  hlen = hlen + 1
  local i = hlen
  while i > 1 do
    local p = i >> 1
    if h_dist[p] <= d then
      break
    end
    h_dist[i] = h_dist[p]
    h_node[i] = h_node[p]
    i = p
  end
  h_dist[i] = d
  h_node[i] = node
end

local function heap_pop()
  local top_d = h_dist[1]
  local top_n = h_node[1]
  local n = hlen - 1
  hlen = n
  if n > 0 then
    local last_d = h_dist[n + 1]
    local last_n = h_node[n + 1]
    local i = 1
    while true do
      local l = i << 1
      if l > n then
        break
      end
      local r = l + 1
      local c = (r <= n and h_dist[r] < h_dist[l]) and r or l
      if last_d <= h_dist[c] then
        break
      end
      h_dist[i] = h_dist[c]
      h_node[i] = h_node[c]
      i = c
    end
    h_dist[i] = last_d
    h_node[i] = last_n
  end
  return top_d, top_n
end

local checksum = 0
local max_dist = 0

for src = 1, 3 do
  for i = 1, NUM_NODES do
    dist[i] = INF_DIST
  end
  hlen = 0
  dist[src] = 0
  heap_push(0, src)

  while hlen > 0 do
    local cd, cn = heap_pop()
    if cd <= dist[cn] then
      local base = (cn - 1) * DEG
      for k = 1, DEG do
        local v = to[base + k]
        local nd = cd + wt[base + k]
        if nd < dist[v] then
          dist[v] = nd
          heap_push(nd, v)
        end
      end
    end
  end

  for i = 1, NUM_NODES do
    local d = dist[i]
    checksum = checksum + d
    if d > max_dist then
      max_dist = d
    end
  end
end

io.write(string.format("RESULT=%u %u\n", checksum, max_dist))
