local function round_i64(x)
  if x < 0.0 then
    return math.ceil(x - 0.5)
  end
  return math.floor(x + 0.5)
end

local function run_matmul(n)
  local a = table.create(n)
  local b = table.create(n)
  local c = table.create(n)

  for i = 0, n - 1 do
    local ai = table.create(n)
    local bi = table.create(n)
    local ci = table.create(n)
    local i131 = i * 131
    local i37 = i * 37
    for j = 0, n - 1 do
      ai[j + 1] = (((i131 + j * 17) & 1023) - 512.0) / 512.0
      bi[j + 1] = (((i37 + j * 97) & 1023) - 512.0) / 512.0
      ci[j + 1] = 0.0
    end
    a[i + 1] = ai
    b[i + 1] = bi
    c[i + 1] = ci
  end

  for i = 1, n do
    local ai = a[i]
    local ci = c[i]
    for k = 1, n do
      local aik = ai[k]
      local bk = b[k]
      for j = 1, n do
        ci[j] = ci[j] + aik * bk[j]
      end
    end
  end

  local trace = 0.0
  for i = 1, n do
    trace = trace + c[i][i]
  end

  local sample = 0.0
  local nn = n * n
  local idx = 0
  while idx < nn do
    local r = idx // n
    local col = idx - r * n
    sample = sample + c[r + 1][col + 1]
    idx = idx + 7
  end

  return round_i64(trace * 1000000.0), round_i64(sample * 1000000.0)
end

local tr, sp = run_matmul(512)
io.write(string.format("RESULT=%d:%d\n", tr, sp))
