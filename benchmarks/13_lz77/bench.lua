local byte = string.byte
local char = string.char
local unpack = string.unpack
local concat = table.concat

local CORPUS_LEN = 16 * 1024 * 1024
local HASH_SIZE = 65536
local MAX_DIST = 32767
local MAX_MATCH = 131

local function lz77_compress(src)
  local n = #src
  local ht = table.create(HASH_SIZE)
  local out = {}
  local op = 0
  local ip = 1
  local lit_start = 1

  while ip + 3 <= n do
    local v = unpack("<I4", src, ip)
    local h = (((v * 2654435761) & 0xFFFFFFFF) >> 16) + 1
    local cand = ht[h]
    ht[h] = ip

    local best_len = 0
    local best_dist = 0
    if cand and ip > cand and (ip - cand) <= MAX_DIST then
      if unpack("<I4", src, cand) == v then
        local max_l = n - ip + 1
        if max_l > MAX_MATCH then
          max_l = MAX_MATCH
        end
        local mlen = 4
        while mlen < max_l and byte(src, cand + mlen) == byte(src, ip + mlen) do
          mlen = mlen + 1
        end
        best_len = mlen
        best_dist = ip - cand
      end
    end

    if best_len >= 4 then
      while lit_start < ip do
        local chunk = ip - lit_start
        if chunk > 128 then
          chunk = 128
        end
        op = op + 1
        out[op] = char(chunk - 1)
        op = op + 1
        out[op] = src:sub(lit_start, lit_start + chunk - 1)
        lit_start = lit_start + chunk
      end
      op = op + 1
      out[op] = char(128 + (best_len - 4), best_dist & 0xFF, (best_dist >> 8) & 0xFF)

      local next_ip = ip + best_len
      local cur = ip + 1
      while cur < next_ip and cur + 3 <= n do
        local cv = unpack("<I4", src, cur)
        ht[(((cv * 2654435761) & 0xFFFFFFFF) >> 16) + 1] = cur
        cur = cur + 1
      end
      ip = next_ip
      lit_start = ip
    else
      ip = ip + 1
    end
  end

  while lit_start <= n do
    local chunk = n - lit_start + 1
    if chunk > 128 then
      chunk = 128
    end
    op = op + 1
    out[op] = char(chunk - 1)
    op = op + 1
    out[op] = src:sub(lit_start, lit_start + chunk - 1)
    lit_start = lit_start + chunk
  end

  return concat(out)
end

local function lz77_decompress(comp, expected_len)
  local dec = table.create(expected_len)
  local comp_len = #comp
  local ip = 1
  local op = 0

  while ip <= comp_len do
    local tag = byte(comp, ip)
    ip = ip + 1
    if tag < 128 then
      local len = tag + 1
      for k = 0, len - 1 do
        op = op + 1
        dec[op] = byte(comp, ip + k)
      end
      ip = ip + len
    else
      local len = (tag - 128) + 4
      local dist = byte(comp, ip) | (byte(comp, ip + 1) << 8)
      ip = ip + 2
      local match_pos = op - dist
      for k = 1, len do
        op = op + 1
        dec[op] = dec[match_pos + k]
      end
    end
  end

  return dec, op
end

local phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
local plen = #phrase
local phrases = {}
for d = 0, 7 do
  phrases[d] = phrase:sub(1, 11) .. char(48 + d) .. phrase:sub(13)
end

local parts = {}
local nparts = 0
local rng = 0x123456789ABCDEF0
local pos = 0
local run_buf = table.create(24)

while pos < CORPUS_LEN do
  rng = rng + 0x9E3779B97F4A7C15
  local z = rng
  z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
  z = (z ~ (z >> 27)) * 0x94D049BB133111EB
  z = z ~ (z >> 31)
  if (z & 3) ~= 0 then
    local take = CORPUS_LEN - pos
    local d = (z >> 4) & 7
    nparts = nparts + 1
    if take >= plen then
      parts[nparts] = phrases[d]
      pos = pos + plen
    else
      if take > 12 then
        parts[nparts] = phrases[d]:sub(1, take)
      else
        parts[nparts] = phrase:sub(1, take)
      end
      pos = pos + take
    end
  else
    local run = 8 + ((z >> 8) & 15)
    local rem = CORPUS_LEN - pos
    if run > rem then
      run = rem
    end
    for k = 0, run - 1 do
      run_buf[k + 1] = ((z >> ((k & 7) * 8)) ~ (pos + k)) & 0xFF
    end
    nparts = nparts + 1
    parts[nparts] = char(table.unpack(run_buf, 1, run))
    pos = pos + run
  end
end

local src = concat(parts)
parts = nil

local comp = lz77_compress(src)
local dec, dec_len = lz77_decompress(comp, CORPUS_LEN)
if dec_len ~= CORPUS_LEN then
  error("decompressed length mismatch")
end

local h = 0xcbf29ce484222325
for i = 1, CORPUS_LEN do
  local b = dec[i]
  if b ~= byte(src, i) then
    error("decompressed content mismatch")
  end
  h = (h ~ b) * 1099511628211
end

io.write(string.format("RESULT=%d:%u\n", #comp, h))
