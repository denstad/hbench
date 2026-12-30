local MAT_N = 1024
local THREADS = 16

local function round_i64(x)
  if x < 0.0 then
    return math.ceil(x - 0.5)
  end
  return math.floor(x + 0.5)
end

local function run_worker(tid)
  local n = MAT_N
  local rows_per = n // THREADS
  local r0 = tid * rows_per
  local r1 = r0 + rows_per

  local b = table.create(n)
  for k = 0, n - 1 do
    local bk = table.create(n)
    local k37 = k * 37
    for j = 0, n - 1 do
      bk[j + 1] = (((k37 + j * 97) & 1023) - 512.0) / 512.0
    end
    b[k + 1] = bk
  end

  local ci = table.create(n)
  local ai = table.create(n)
  local out = table.create(rows_per)
  local oi = 0

  for i = r0, r1 - 1 do
    local i131 = i * 131
    for j = 0, n - 1 do
      ai[j + 1] = (((i131 + j * 17) & 1023) - 512.0) / 512.0
      ci[j + 1] = 0.0
    end
    for k = 1, n do
      local aik = ai[k]
      local bk = b[k]
      for j = 1, n do
        ci[j] = ci[j] + aik * bk[j]
      end
    end
    local diag = ci[i + 1]
    local rem = (i * n) % 7
    local j = (rem == 0) and 0 or (7 - rem)
    local rsample = 0.0
    while j < n do
      rsample = rsample + ci[j + 1]
      j = j + 7
    end
    oi = oi + 1
    out[oi] = string.format("%.17g %.17g\n", diag, rsample)
  end

  io.write(table.concat(out))
end

if arg[1] == "--worker" then
  run_worker(tonumber(arg[2]))
  return
end

local script = "'" .. arg[0]:gsub("'", "'\\''") .. "'"
local pipes = table.create(THREADS)
for t = 0, THREADS - 1 do
  pipes[t + 1] = assert(io.popen(string.format("lua %s --worker %d", script, t), "r"))
end

local trace = 0.0
local sample = 0.0
for t = 1, THREADS do
  local p = pipes[t]
  for line in p:lines() do
    local d, s = line:match("(%S+)%s+(%S+)")
    if d then
      trace = trace + tonumber(d)
      sample = sample + tonumber(s)
    end
  end
  p:close()
end

local tr = round_i64(trace * 1000000.0)
local sp = round_i64(sample * 1000000.0)
io.write(string.format("RESULT=%d:%d\n", tr, sp))
