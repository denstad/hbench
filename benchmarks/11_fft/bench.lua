local cos = math.cos
local sin = math.sin

local FFT_N = 262144
local FFT_PASSES = 12
local PI = 3.14159265358979323846

local function round_i64(x)
  if x < 0.0 then
    return math.ceil(x - 0.5)
  end
  return math.floor(x + 0.5)
end

local function fft_inplace(re, im, n)
  local j = 0
  for i = 1, n - 1 do
    local bit = n >> 1
    while (j & bit) ~= 0 do
      j = j ~ bit
      bit = bit >> 1
    end
    j = j ~ bit
    if i < j then
      local i1, j1 = i + 1, j + 1
      re[i1], re[j1] = re[j1], re[i1]
      im[i1], im[j1] = im[j1], im[i1]
    end
  end

  local len = 2
  while len <= n do
    local half = len >> 1
    local ang = -2.0 * PI / len
    local wlen_r = cos(ang)
    local wlen_i = sin(ang)
    local i = 0
    while i < n do
      local wr = 1.0
      local wi = 0.0
      for k = 1, half do
        local u = i + k
        local v = u + half
        local rv = re[v]
        local iv = im[v]
        local vr = rv * wr - iv * wi
        local vi = rv * wi + iv * wr
        local ur = re[u]
        local ui = im[u]
        re[u] = ur + vr
        im[u] = ui + vi
        re[v] = ur - vr
        im[v] = ui - vi
        local nwr = wr * wlen_r - wi * wlen_i
        wi = wr * wlen_i + wi * wlen_r
        wr = nwr
      end
      i = i + len
    end
    len = len << 1
  end
end

local re = table.create(FFT_N)
local im = table.create(FFT_N)

local sum_r = 0.0
local sum_i = 0.0

for p = 0, FFT_PASSES - 1 do
  local p31 = p * 31 + 19
  local p97 = p * 97 + 7
  for i = 0, FFT_N - 1 do
    local v1 = (i * 73 + p31) & 1023
    local v2 = (i * 19 + p97) & 1023
    re[i + 1] = (v1 - 512.0) / 512.0
    im[i + 1] = (v2 - 512.0) / 1024.0
  end
  fft_inplace(re, im, FFT_N)
  for i = 1, FFT_N, 17 do
    sum_r = sum_r + re[i]
    sum_i = sum_i + im[i]
  end
end

local qr = round_i64(sum_r * 100.0)
local qi = round_i64(sum_i * 100.0)
io.write(string.format("RESULT=%d:%d\n", qr, qi))
