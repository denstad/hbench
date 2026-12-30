IV = StaticArray[
  0x6A09E667_u32, 0xBB67AE85_u32, 0x3C6EF372_u32, 0xA54FF53A_u32,
  0x510E527F_u32, 0x9B05688C_u32, 0x1F83D9AB_u32, 0x5BE0CD19_u32,
]

MSG_PERM = StaticArray[2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]

FLAG_CHUNK_START = 1_u32
FLAG_CHUNK_END   = 2_u32
FLAG_PARENT      = 4_u32
FLAG_ROOT        = 8_u32

@[AlwaysInline]
def rotr32(x : UInt32, n : Int32) : UInt32
  x.unsafe_shr(n) | x.unsafe_shl(32 &- n)
end

@[AlwaysInline]
def load_u32_le(p : Pointer(UInt8)) : UInt32
  p[0].to_u32 |
    p[1].to_u32.unsafe_shl(8) |
    p[2].to_u32.unsafe_shl(16) |
    p[3].to_u32.unsafe_shl(24)
end

@[AlwaysInline]
def g_fn(st : Pointer(UInt32), a : Int32, b : Int32, c : Int32, d : Int32, mx : UInt32, my : UInt32) : Nil
  st[a] = st[a] &+ st[b] &+ mx
  st[d] = rotr32(st[d] ^ st[a], 16)
  st[c] = st[c] &+ st[d]
  st[b] = rotr32(st[b] ^ st[c], 12)
  st[a] = st[a] &+ st[b] &+ my
  st[d] = rotr32(st[d] ^ st[a], 8)
  st[c] = st[c] &+ st[d]
  st[b] = rotr32(st[b] ^ st[c], 7)
end

def blake3_compress(
  cv : Pointer(UInt32),
  block_words : Pointer(UInt32),
  counter : UInt64,
  block_len : UInt32,
  flags : UInt32,
  out_buf : Pointer(UInt32)
) : Nil
  st_arr = uninitialized UInt32[16]
  m_arr = uninitialized UInt32[16]
  tmp_arr = uninitialized UInt32[16]
  st = st_arr.to_unsafe
  m = m_arr.to_unsafe
  tmp = tmp_arr.to_unsafe
  iv = IV.to_unsafe
  perm = MSG_PERM.to_unsafe

  i = 0
  while i < 8
    st[i] = cv[i]
    i &+= 1
  end
  st[8] = iv[0]; st[9] = iv[1]; st[10] = iv[2]; st[11] = iv[3]
  st[12] = (counter & 0xFFFFFFFF_u64).to_u32
  st[13] = counter.unsafe_shr(32).to_u32
  st[14] = block_len
  st[15] = flags

  i = 0
  while i < 16
    m[i] = block_words[i]
    i &+= 1
  end

  r = 0
  while r < 7
    g_fn(st, 0, 4, 8, 12, m[0], m[1])
    g_fn(st, 1, 5, 9, 13, m[2], m[3])
    g_fn(st, 2, 6, 10, 14, m[4], m[5])
    g_fn(st, 3, 7, 11, 15, m[6], m[7])
    g_fn(st, 0, 5, 10, 15, m[8], m[9])
    g_fn(st, 1, 6, 11, 12, m[10], m[11])
    g_fn(st, 2, 7, 8, 13, m[12], m[13])
    g_fn(st, 3, 4, 9, 14, m[14], m[15])
    if r < 6
      i = 0
      while i < 16
        tmp[i] = m[perm[i]]
        i &+= 1
      end
      i = 0
      while i < 16
        m[i] = tmp[i]
        i &+= 1
      end
    end
    r &+= 1
  end

  i = 0
  while i < 8
    out_buf[i] = st[i] ^ st[i &+ 8]
    out_buf[i &+ 8] = st[i &+ 8] ^ cv[i]
    i &+= 1
  end
end

def hash_chunk_1024(chunk : Pointer(UInt8), chunk_counter : UInt64, out_cv : Pointer(UInt32)) : Nil
  cv_arr = uninitialized UInt32[8]
  words_arr = uninitialized UInt32[16]
  out_arr = uninitialized UInt32[16]
  cv = cv_arr.to_unsafe
  words = words_arr.to_unsafe
  out_buf = out_arr.to_unsafe
  iv = IV.to_unsafe

  i = 0
  while i < 8
    cv[i] = iv[i]
    i &+= 1
  end

  b = 0
  while b < 16
    bp = chunk + (b &* 64)
    i = 0
    while i < 16
      words[i] = load_u32_le(bp + (i &* 4))
      i &+= 1
    end
    fl = 0_u32
    fl |= FLAG_CHUNK_START if b == 0
    fl |= FLAG_CHUNK_END if b == 15
    blake3_compress(cv, words, chunk_counter, 64_u32, fl, out_buf)
    i = 0
    while i < 8
      cv[i] = out_buf[i]
      i &+= 1
    end
    b &+= 1
  end

  i = 0
  while i < 8
    out_cv[i] = cv[i]
    i &+= 1
  end
end

buf_len = 1_048_576_i64
buf = Pointer(UInt8).malloc(buf_len)
i = 0_u64
while i < buf_len.to_u64
  buf[i] = (((i &* 31_u64 &+ 17_u64) ^ i.unsafe_shr(7)) & 0xFF_u64).to_u8
  i &+= 1_u64
end

cv_stack = Pointer(UInt32).malloc(54 * 8)
stack_len = 0
chunk_counter = 0_u64
iv = IV.to_unsafe

new_cv_arr = uninitialized UInt32[8]
words_arr = uninitialized UInt32[16]
out_arr = uninitialized UInt32[16]
new_cv = new_cv_arr.to_unsafe
words = words_arr.to_unsafe
out_buf = out_arr.to_unsafe

rep = 0
while rep < 128
  off = 0_i64
  while off < buf_len
    hash_chunk_1024(buf + off, chunk_counter, new_cv)
    chunk_counter &+= 1_u64
    total_chunks = chunk_counter
    while (total_chunks & 1_u64) == 0_u64
      stack_len &-= 1
      base = stack_len &* 8
      j = 0
      while j < 8
        words[j] = cv_stack[base &+ j]
        words[8 &+ j] = new_cv[j]
        j &+= 1
      end
      fl = FLAG_PARENT
      fl |= FLAG_ROOT if total_chunks == 131_072_u64 && stack_len == 0
      blake3_compress(iv, words, 0_u64, 64_u32, fl, out_buf)
      j = 0
      while j < 8
        new_cv[j] = out_buf[j]
        j &+= 1
      end
      total_chunks = total_chunks.unsafe_shr(1)
    end
    base = stack_len &* 8
    j = 0
    while j < 8
      cv_stack[base &+ j] = new_cv[j]
      j &+= 1
    end
    stack_len &+= 1
    off &+= 1024_i64
  end
  rep &+= 1
end

digest = Slice(UInt8).new(32, 0_u8)
j = 0
while j < 8
  w = cv_stack[j]
  digest[j &* 4] = (w & 0xFF_u32).to_u8
  digest[j &* 4 &+ 1] = (w.unsafe_shr(8) & 0xFF_u32).to_u8
  digest[j &* 4 &+ 2] = (w.unsafe_shr(16) & 0xFF_u32).to_u8
  digest[j &* 4 &+ 3] = (w.unsafe_shr(24) & 0xFF_u32).to_u8
  j &+= 1
end

puts "RESULT=#{digest.hexstring}"
