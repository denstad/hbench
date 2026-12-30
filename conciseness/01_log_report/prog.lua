local function split_csv(line)
  local fields = {}
  local start = 1
  while true do
    local pos = line:find(",", start, true)
    if not pos then
      fields[#fields + 1] = line:sub(start)
      break
    end
    fields[#fields + 1] = line:sub(start, pos - 1)
    start = pos + 1
  end
  return fields
end

local function parse_u64(s)
  if not s or not s:match("^%d+$") then
    return nil
  end
  return math.tointeger(s)
end

local header_seen = false
local matched = 0
local filtered = 0
local malformed = 0
local groups = {}

for raw in io.stdin:lines() do
  local line = raw:match("^%s*(.-)%s*$")
  if line ~= "" and line:sub(1, 1) ~= "#" then
    if not header_seen and line == "ts,env,service,path,status,latency_ms,bytes" then
      header_seen = true
    else
      local parts = split_csv(line)
      if #parts ~= 7 then
        malformed = malformed + 1
      else
        local ts = parse_u64(parts[1])
        local env = parts[2]
        local svc = parts[3]
        local path = parts[4]
        local status = parse_u64(parts[5])
        local lat = parse_u64(parts[6])
        local nbytes = parse_u64(parts[7])

        if not ts or env == "" or svc == "" or path == ""
            or not status or status < 100 or status > 599
            or not lat or not nbytes then
          malformed = malformed + 1
        elseif env ~= "prod" or path == "/health" then
          filtered = filtered + 1
        else
          matched = matched + 1
          local g = groups[svc]
          if not g then
            g = { errors = 0, bytes = 0, sum_lat = 0, lats = {} }
            groups[svc] = g
          end
          if status >= 500 then
            g.errors = g.errors + 1
          end
          g.bytes = g.bytes + nbytes
          g.sum_lat = g.sum_lat + lat
          g.lats[#g.lats + 1] = lat
        end
      end
    end
  end
end

local services = {}
for name, g in pairs(groups) do
  local lats = g.lats
  table.sort(lats)
  local cnt = #lats
  local rank = (95 * cnt + 99) // 100
  if rank < 1 then
    rank = 1
  elseif rank > cnt then
    rank = cnt
  end
  services[#services + 1] = {
    service = name,
    count = cnt,
    errors = g.errors,
    bytes = g.bytes,
    min_ms = lats[1],
    avg_ms = g.sum_lat // cnt,
    p95_ms = lats[rank],
    max_ms = lats[cnt],
  }
end

table.sort(services, function(a, b)
  if a.errors ~= b.errors then
    return a.errors > b.errors
  end
  if a.p95_ms ~= b.p95_ms then
    return a.p95_ms > b.p95_ms
  end
  return a.service < b.service
end)

local items = {}
for i = 1, #services do
  local s = services[i]
  items[i] = string.format(
    '{"service":"%s","count":%d,"errors":%d,"bytes":%d,"min_ms":%d,"avg_ms":%d,"p95_ms":%d,"max_ms":%d}',
    s.service, s.count, s.errors, s.bytes, s.min_ms, s.avg_ms, s.p95_ms, s.max_ms
  )
end

io.write(string.format(
  'RESULT={"matched":%d,"filtered":%d,"malformed":%d,"services":[%s]}\n',
  matched, filtered, malformed, table.concat(items, ",")
))
