local unpack = string.unpack
local char = string.char
local concat = table.concat

local K = {
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local BLK_FMT = ">I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4"
local w = table.create(64)

local function sha256_init()
  return {
    h = {
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
      0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    },
    buf = "",
    total_len = 0,
  }
end

local function sha256_compress(st, data, off)
  local h = st.h
  local w1, w2, w3, w4, w5, w6, w7, w8,
        w9, w10, w11, w12, w13, w14, w15, w16 = unpack(BLK_FMT, data, off)
  w[1], w[2], w[3], w[4] = w1, w2, w3, w4
  w[5], w[6], w[7], w[8] = w5, w6, w7, w8
  w[9], w[10], w[11], w[12] = w9, w10, w11, w12
  w[13], w[14], w[15], w[16] = w13, w14, w15, w16

  for i = 17, 64 do
    local x = w[i - 15]
    local s0 = ((x >> 7) | (x << 25)) ~ ((x >> 18) | (x << 14)) ~ (x >> 3)
    local y = w[i - 2]
    local s1 = ((y >> 17) | (y << 15)) ~ ((y >> 19) | (y << 13)) ~ (y >> 10)
    w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF
  end

  local a, b, c, d = h[1], h[2], h[3], h[4]
  local e, f, g, hh = h[5], h[6], h[7], h[8]

  for i = 1, 64 do
    local s1 = ((e >> 6) | (e << 26)) ~ ((e >> 11) | (e << 21)) ~ ((e >> 25) | (e << 7))
    local ch = (e & f) ~ ((~e) & g)
    local t1 = (hh + s1 + ch + K[i] + w[i]) & 0xFFFFFFFF
    local s0 = ((a >> 2) | (a << 30)) ~ ((a >> 13) | (a << 19)) ~ ((a >> 22) | (a << 10))
    local maj = (a & b) ~ (a & c) ~ (b & c)
    local t2 = (s0 + maj) & 0xFFFFFFFF
    hh = g
    g = f
    f = e
    e = (d + t1) & 0xFFFFFFFF
    d = c
    c = b
    b = a
    a = (t1 + t2) & 0xFFFFFFFF
  end

  h[1] = (h[1] + a) & 0xFFFFFFFF
  h[2] = (h[2] + b) & 0xFFFFFFFF
  h[3] = (h[3] + c) & 0xFFFFFFFF
  h[4] = (h[4] + d) & 0xFFFFFFFF
  h[5] = (h[5] + e) & 0xFFFFFFFF
  h[6] = (h[6] + f) & 0xFFFFFFFF
  h[7] = (h[7] + g) & 0xFFFFFFFF
  h[8] = (h[8] + hh) & 0xFFFFFFFF
end

local function sha256_update(st, data)
  local len = #data
  st.total_len = st.total_len + len
  local off = 1
  local blen = #st.buf
  if blen > 0 then
    local need = 64 - blen
    if len < need then
      st.buf = st.buf .. data
      return
    end
    st.buf = st.buf .. data:sub(1, need)
    sha256_compress(st, st.buf, 1)
    st.buf = ""
    off = off + need
  end
  while off + 63 <= len do
    sha256_compress(st, data, off)
    off = off + 64
  end
  if off <= len then
    st.buf = data:sub(off)
  end
end

local function sha256_finish(st)
  local bits = st.total_len * 8
  local pad = st.buf .. "\x80"
  local rem = #pad % 64
  local zeros = (rem <= 56) and (56 - rem) or (120 - rem)
  pad = pad .. string.rep("\0", zeros) .. string.pack(">I8", bits)
  for off = 1, #pad, 64 do
    sha256_compress(st, pad, off)
  end
  local h = st.h
  return string.format(
    "%08x%08x%08x%08x%08x%08x%08x%08x",
    h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
  )
end

local chunk_len = 1048576
local pieces = table.create(chunk_len // 1024)
local tmp = table.create(1024)
for blk = 0, (chunk_len // 1024) - 1 do
  local base = blk * 1024
  for j = 0, 1023 do
    local i = base + j
    tmp[j + 1] = ((i * 31 + 17) ~ (i >> 7)) & 0xFF
  end
  pieces[blk + 1] = char(table.unpack(tmp, 1, 1024))
end
local chunk = concat(pieces)

local st = sha256_init()
for _ = 1, 128 do
  sha256_update(st, chunk)
end
local hex = sha256_finish(st)
io.write("RESULT=" .. hex .. "\n")
