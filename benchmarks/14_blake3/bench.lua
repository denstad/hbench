local unpack = string.unpack
local char = string.char
local concat = table.concat

local IV0, IV1, IV2, IV3 = 0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A
local IV4, IV5, IV6, IV7 = 0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19

local FLAG_CHUNK_START = 1
local FLAG_CHUNK_END = 2
local FLAG_PARENT = 4
local FLAG_ROOT = 8

local BLK_FMT = "<I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4"

local function blake3_compress(
  cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7,
  m0, m1, m2, m3, m4, m5, m6, m7,
  m8, m9, m10, m11, m12, m13, m14, m15,
  ctr_lo, ctr_hi, block_len, flags
)
  local s0, s1, s2, s3 = cv0, cv1, cv2, cv3
  local s4, s5, s6, s7 = cv4, cv5, cv6, cv7
  local s8, s9, s10, s11 = IV0, IV1, IV2, IV3
  local s12, s13, s14, s15 = ctr_lo, ctr_hi, block_len, flags

  for r = 1, 7 do
    -- Column 0: (0, 4, 8, 12, m0, m1)
    s0 = (s0 + s4 + m0) & 0xFFFFFFFF
    s12 = s12 ~ s0; s12 = ((s12 >> 16) | (s12 << 16)) & 0xFFFFFFFF
    s8 = (s8 + s12) & 0xFFFFFFFF
    s4 = s4 ~ s8; s4 = ((s4 >> 12) | (s4 << 20)) & 0xFFFFFFFF
    s0 = (s0 + s4 + m1) & 0xFFFFFFFF
    s12 = s12 ~ s0; s12 = ((s12 >> 8) | (s12 << 24)) & 0xFFFFFFFF
    s8 = (s8 + s12) & 0xFFFFFFFF
    s4 = s4 ~ s8; s4 = ((s4 >> 7) | (s4 << 25)) & 0xFFFFFFFF

    -- Column 1: (1, 5, 9, 13, m2, m3)
    s1 = (s1 + s5 + m2) & 0xFFFFFFFF
    s13 = s13 ~ s1; s13 = ((s13 >> 16) | (s13 << 16)) & 0xFFFFFFFF
    s9 = (s9 + s13) & 0xFFFFFFFF
    s5 = s5 ~ s9; s5 = ((s5 >> 12) | (s5 << 20)) & 0xFFFFFFFF
    s1 = (s1 + s5 + m3) & 0xFFFFFFFF
    s13 = s13 ~ s1; s13 = ((s13 >> 8) | (s13 << 24)) & 0xFFFFFFFF
    s9 = (s9 + s13) & 0xFFFFFFFF
    s5 = s5 ~ s9; s5 = ((s5 >> 7) | (s5 << 25)) & 0xFFFFFFFF

    -- Column 2: (2, 6, 10, 14, m4, m5)
    s2 = (s2 + s6 + m4) & 0xFFFFFFFF
    s14 = s14 ~ s2; s14 = ((s14 >> 16) | (s14 << 16)) & 0xFFFFFFFF
    s10 = (s10 + s14) & 0xFFFFFFFF
    s6 = s6 ~ s10; s6 = ((s6 >> 12) | (s6 << 20)) & 0xFFFFFFFF
    s2 = (s2 + s6 + m5) & 0xFFFFFFFF
    s14 = s14 ~ s2; s14 = ((s14 >> 8) | (s14 << 24)) & 0xFFFFFFFF
    s10 = (s10 + s14) & 0xFFFFFFFF
    s6 = s6 ~ s10; s6 = ((s6 >> 7) | (s6 << 25)) & 0xFFFFFFFF

    -- Column 3: (3, 7, 11, 15, m6, m7)
    s3 = (s3 + s7 + m6) & 0xFFFFFFFF
    s15 = s15 ~ s3; s15 = ((s15 >> 16) | (s15 << 16)) & 0xFFFFFFFF
    s11 = (s11 + s15) & 0xFFFFFFFF
    s7 = s7 ~ s11; s7 = ((s7 >> 12) | (s7 << 20)) & 0xFFFFFFFF
    s3 = (s3 + s7 + m7) & 0xFFFFFFFF
    s15 = s15 ~ s3; s15 = ((s15 >> 8) | (s15 << 24)) & 0xFFFFFFFF
    s11 = (s11 + s15) & 0xFFFFFFFF
    s7 = s7 ~ s11; s7 = ((s7 >> 7) | (s7 << 25)) & 0xFFFFFFFF

    -- Diagonal 0: (0, 5, 10, 15, m8, m9)
    s0 = (s0 + s5 + m8) & 0xFFFFFFFF
    s15 = s15 ~ s0; s15 = ((s15 >> 16) | (s15 << 16)) & 0xFFFFFFFF
    s10 = (s10 + s15) & 0xFFFFFFFF
    s5 = s5 ~ s10; s5 = ((s5 >> 12) | (s5 << 20)) & 0xFFFFFFFF
    s0 = (s0 + s5 + m9) & 0xFFFFFFFF
    s15 = s15 ~ s0; s15 = ((s15 >> 8) | (s15 << 24)) & 0xFFFFFFFF
    s10 = (s10 + s15) & 0xFFFFFFFF
    s5 = s5 ~ s10; s5 = ((s5 >> 7) | (s5 << 25)) & 0xFFFFFFFF

    -- Diagonal 1: (1, 6, 11, 12, m10, m11)
    s1 = (s1 + s6 + m10) & 0xFFFFFFFF
    s12 = s12 ~ s1; s12 = ((s12 >> 16) | (s12 << 16)) & 0xFFFFFFFF
    s11 = (s11 + s12) & 0xFFFFFFFF
    s6 = s6 ~ s11; s6 = ((s6 >> 12) | (s6 << 20)) & 0xFFFFFFFF
    s1 = (s1 + s6 + m11) & 0xFFFFFFFF
    s12 = s12 ~ s1; s12 = ((s12 >> 8) | (s12 << 24)) & 0xFFFFFFFF
    s11 = (s11 + s12) & 0xFFFFFFFF
    s6 = s6 ~ s11; s6 = ((s6 >> 7) | (s6 << 25)) & 0xFFFFFFFF

    -- Diagonal 2: (2, 7, 8, 13, m12, m13)
    s2 = (s2 + s7 + m12) & 0xFFFFFFFF
    s13 = s13 ~ s2; s13 = ((s13 >> 16) | (s13 << 16)) & 0xFFFFFFFF
    s8 = (s8 + s13) & 0xFFFFFFFF
    s7 = s7 ~ s8; s7 = ((s7 >> 12) | (s7 << 20)) & 0xFFFFFFFF
    s2 = (s2 + s7 + m13) & 0xFFFFFFFF
    s13 = s13 ~ s2; s13 = ((s13 >> 8) | (s13 << 24)) & 0xFFFFFFFF
    s8 = (s8 + s13) & 0xFFFFFFFF
    s7 = s7 ~ s8; s7 = ((s7 >> 7) | (s7 << 25)) & 0xFFFFFFFF

    -- Diagonal 3: (3, 4, 9, 14, m14, m15)
    s3 = (s3 + s4 + m14) & 0xFFFFFFFF
    s14 = s14 ~ s3; s14 = ((s14 >> 16) | (s14 << 16)) & 0xFFFFFFFF
    s9 = (s9 + s14) & 0xFFFFFFFF
    s4 = s4 ~ s9; s4 = ((s4 >> 12) | (s4 << 20)) & 0xFFFFFFFF
    s3 = (s3 + s4 + m15) & 0xFFFFFFFF
    s14 = s14 ~ s3; s14 = ((s14 >> 8) | (s14 << 24)) & 0xFFFFFFFF
    s9 = (s9 + s14) & 0xFFFFFFFF
    s4 = s4 ~ s9; s4 = ((s4 >> 7) | (s4 << 25)) & 0xFFFFFFFF

    if r < 7 then
      m0, m1, m2, m3, m4, m5, m6, m7, m8, m9, m10, m11, m12, m13, m14, m15 =
        m2, m6, m3, m10, m7, m0, m4, m13, m1, m11, m12, m5, m9, m14, m15, m8
    end
  end

  return s0 ~ s8, s1 ~ s9, s2 ~ s10, s3 ~ s11, s4 ~ s12, s5 ~ s13, s6 ~ s14, s7 ~ s15
end

local function hash_chunk_1024(buf, base_off, chunk_counter)
  local cv0, cv1, cv2, cv3 = IV0, IV1, IV2, IV3
  local cv4, cv5, cv6, cv7 = IV4, IV5, IV6, IV7
  local ctr_lo = chunk_counter & 0xFFFFFFFF
  local ctr_hi = (chunk_counter >> 32) & 0xFFFFFFFF

  for b = 0, 15 do
    local m0, m1, m2, m3, m4, m5, m6, m7,
          m8, m9, m10, m11, m12, m13, m14, m15 = unpack(BLK_FMT, buf, base_off + b * 64)
    local fl = 0
    if b == 0 then
      fl = FLAG_CHUNK_START
    elseif b == 15 then
      fl = FLAG_CHUNK_END
    end
    cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7 = blake3_compress(
      cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7,
      m0, m1, m2, m3, m4, m5, m6, m7,
      m8, m9, m10, m11, m12, m13, m14, m15,
      ctr_lo, ctr_hi, 64, fl
    )
  end

  return cv0, cv1, cv2, cv3, cv4, cv5, cv6, cv7
end

local buf_len = 1048576
local pieces = table.create(buf_len // 1024)
local tmp = table.create(1024)
for blk = 0, (buf_len // 1024) - 1 do
  local base = blk * 1024
  for j = 0, 1023 do
    local i = base + j
    tmp[j + 1] = ((i * 31 + 17) ~ (i >> 7)) & 0xFF
  end
  pieces[blk + 1] = char(table.unpack(tmp, 1, 1024))
end
local buf = concat(pieces)

local cv_stack = {}
for i = 1, 54 do
  cv_stack[i] = table.create(8)
end
local stack_len = 0
local chunk_counter = 0

for _ = 1, 128 do
  for off = 1, buf_len, 1024 do
    local c0, c1, c2, c3, c4, c5, c6, c7 = hash_chunk_1024(buf, off, chunk_counter)
    chunk_counter = chunk_counter + 1
    local total_chunks = chunk_counter
    while (total_chunks & 1) == 0 do
      local left = cv_stack[stack_len]
      stack_len = stack_len - 1
      local fl = FLAG_PARENT
      if total_chunks == 131072 and stack_len == 0 then
        fl = fl | FLAG_ROOT
      end
      c0, c1, c2, c3, c4, c5, c6, c7 = blake3_compress(
        IV0, IV1, IV2, IV3, IV4, IV5, IV6, IV7,
        left[1], left[2], left[3], left[4], left[5], left[6], left[7], left[8],
        c0, c1, c2, c3, c4, c5, c6, c7,
        0, 0, 64, fl
      )
      total_chunks = total_chunks >> 1
    end
    stack_len = stack_len + 1
    local slot = cv_stack[stack_len]
    slot[1], slot[2], slot[3], slot[4] = c0, c1, c2, c3
    slot[5], slot[6], slot[7], slot[8] = c4, c5, c6, c7
  end
end

local root = cv_stack[1]
local out = {}
for i = 1, 8 do
  local w = root[i]
  out[i] = string.format(
    "%02x%02x%02x%02x",
    w & 0xFF, (w >> 8) & 0xFF, (w >> 16) & 0xFF, (w >> 24) & 0xFF
  )
end
io.write("RESULT=" .. concat(out) .. "\n")
