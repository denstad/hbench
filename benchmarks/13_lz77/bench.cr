CORPUS_LEN = 16_i64 * 1024_i64 * 1024_i64
HASH_SIZE  = 65536_i64
MAX_DIST   = 32767_i64
MAX_MATCH  =   131_i64

@[AlwaysInline]
def load_u32_le(p : Pointer(UInt8)) : UInt32
  p[0].to_u32 |
    p[1].to_u32.unsafe_shl(8) |
    p[2].to_u32.unsafe_shl(16) |
    p[3].to_u32.unsafe_shl(24)
end

@[AlwaysInline]
def hash4(v : UInt32) : UInt32
  (v &* 2654435761_u32).unsafe_shr(16)
end

def lz77_compress(src : Pointer(UInt8), n : Int64, dst : Pointer(UInt8)) : Int64
  ht = Pointer(UInt32).malloc(HASH_SIZE)
  i = 0_i64
  while i < HASH_SIZE
    ht[i] = 0xFFFFFFFF_u32
    i &+= 1_i64
  end

  ip = 0_i64
  op = 0_i64
  lit_start = 0_i64

  while ip &+ 4_i64 <= n
    h = hash4(load_u32_le(src + ip))
    cand = ht[h]
    ht[h] = ip.to_u32

    best_len = 0_i64
    best_dist = 0_i64
    if cand != 0xFFFFFFFF_u32
      cand_i = cand.to_i64
      if ip > cand_i && (ip &- cand_i) <= MAX_DIST
        dist = ip &- cand_i
        max_l = n &- ip
        max_l = MAX_MATCH if max_l > MAX_MATCH
        mlen = 0_i64
        while mlen < max_l && src[cand_i &+ mlen] == src[ip &+ mlen]
          mlen &+= 1_i64
        end
        if mlen >= 4_i64
          best_len = mlen
          best_dist = dist
        end
      end
    end

    if best_len >= 4_i64
      while lit_start < ip
        chunk = ip &- lit_start
        chunk = 128_i64 if chunk > 128_i64
        dst[op] = (chunk &- 1_i64).to_u8
        op &+= 1_i64
        (dst + op).copy_from(src + lit_start, chunk)
        op &+= chunk
        lit_start &+= chunk
      end
      dst[op] = (128_i64 &+ (best_len &- 4_i64)).to_u8
      dst[op &+ 1_i64] = (best_dist & 0xFF_i64).to_u8
      dst[op &+ 2_i64] = (best_dist.unsafe_shr(8) & 0xFF_i64).to_u8
      op &+= 3_i64

      next_ip = ip &+ best_len
      cur = ip &+ 1_i64
      while cur < next_ip && cur &+ 4_i64 <= n
        ht[hash4(load_u32_le(src + cur))] = cur.to_u32
        cur &+= 1_i64
      end
      ip = next_ip
      lit_start = ip
    else
      ip &+= 1_i64
    end
  end

  while lit_start < n
    chunk = n &- lit_start
    chunk = 128_i64 if chunk > 128_i64
    dst[op] = (chunk &- 1_i64).to_u8
    op &+= 1_i64
    (dst + op).copy_from(src + lit_start, chunk)
    op &+= chunk
    lit_start &+= chunk
  end

  op
end

def lz77_decompress(src : Pointer(UInt8), comp_len : Int64, dst : Pointer(UInt8)) : Int64
  ip = 0_i64
  op = 0_i64
  while ip < comp_len
    tag = src[ip]
    ip &+= 1_i64
    if tag < 128_u8
      len = tag.to_i64 &+ 1_i64
      (dst + op).copy_from(src + ip, len)
      ip &+= len
      op &+= len
    else
      len = (tag &- 128_u8).to_i64 &+ 4_i64
      dist = src[ip].to_i64 | src[ip &+ 1_i64].to_i64.unsafe_shl(8)
      ip &+= 2_i64
      match_pos = op &- dist
      k = 0_i64
      while k < len
        dst[op &+ k] = dst[match_pos &+ k]
        k &+= 1_i64
      end
      op &+= len
    end
  end
  op
end

src = Pointer(UInt8).malloc(CORPUS_LEN)
comp = Pointer(UInt8).malloc(CORPUS_LEN &+ CORPUS_LEN // 32_i64 &+ 64_i64)
dec = Pointer(UInt8).malloc(CORPUS_LEN)

phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
plen = phrase.bytesize.to_i64
pptr = phrase.to_unsafe

rng = 0x123456789ABCDEF0_u64
pos = 0_i64
while pos < CORPUS_LEN
  rng &+= 0x9E3779B97F4A7C15_u64
  z = rng
  z = (z ^ z.unsafe_shr(30)) &* 0xBF58476D1CE4E5B9_u64
  z = (z ^ z.unsafe_shr(27)) &* 0x94D049BB133111EB_u64
  z = z ^ z.unsafe_shr(31)
  if (z & 3_u64) != 0_u64
    take = CORPUS_LEN &- pos
    take = plen if take > plen
    (src + pos).copy_from(pptr, take)
    if take > 12_i64
      src[pos &+ 11_i64] = (48_u64 &+ (z.unsafe_shr(4) & 7_u64)).to_u8
    end
    pos &+= take
  else
    run = 8_i64 &+ (z.unsafe_shr(8) & 15_u64).to_i64
    rem = CORPUS_LEN &- pos
    run = rem if run > rem
    k = 0_i64
    while k < run
      sh = ((k & 7_i64) &* 8_i64).to_i32
      src[pos &+ k] = ((z.unsafe_shr(sh) ^ (pos &+ k).to_u64) & 0xFF_u64).to_u8
      k &+= 1_i64
    end
    pos &+= run
  end
end

comp_len = lz77_compress(src, CORPUS_LEN, comp)
dec_len = lz77_decompress(comp, comp_len, dec)
if dec_len != CORPUS_LEN || LibC.memcmp(src, dec, CORPUS_LEN) != 0
  raise "decompress mismatch"
end

h = 14695981039346656037_u64
i = 0_i64
while i < CORPUS_LEN
  h = (h ^ dec[i].to_u64) &* 1099511628211_u64
  i &+= 1_i64
end

puts "RESULT=#{comp_len}:#{h}"
