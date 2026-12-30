IV = StaticArray[
  0x6A09E667_u32, 0xBB67AE85_u32, 0x3C6EF372_u32, 0xA54FF53A_u32,
  0x510E527F_u32, 0x9B05688C_u32, 0x1F83D9AB_u32, 0x5BE0CD19_u32,
]

MSG_PERM = StaticArray[2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]

FLAG_CHUNK_START = 1_u32
FLAG_CHUNK_END   = 2_u32
FLAG_PARENT      = 4_u32
FLAG_ROOT        = 8_u32

THREADS     = 16
CHUNK_BYTES = 4_i64 * 1024_i64 * 1024_i64
NUM_TASKS   = 64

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

def blake3_worker(tid : Int32, buf : Pointer(UInt8), digests : Pointer(UInt8)) : Nil
  cv_stack_arr = uninitialized UInt32[256]
  new_cv_arr = uninitialized UInt32[8]
  words_arr = uninitialized UInt32[16]
  out_arr = uninitialized UInt32[16]
  cv_stack = cv_stack_arr.to_unsafe
  new_cv = new_cv_arr.to_unsafe
  words = words_arr.to_unsafe
  out_buf = out_arr.to_unsafe
  iv = IV.to_unsafe

  task_id = tid
  while task_id < NUM_TASKS
    stack_len = 0
    local_chunks = 0_u64
    base_counter = task_id.to_u64 &* 4096_u64

    off = 0_i64
    while off < CHUNK_BYTES
      hash_chunk_1024(buf + off, base_counter &+ local_chunks, new_cv)
      local_chunks &+= 1_u64
      total_chunks = local_chunks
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
        fl |= FLAG_ROOT if total_chunks == 4096_u64 && stack_len == 0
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

    dst = digests + (task_id &* 32)
    j = 0
    while j < 8
      word = cv_stack[j]
      dst[j &* 4] = (word & 0xFF_u32).to_u8
      dst[j &* 4 &+ 1] = (word.unsafe_shr(8) & 0xFF_u32).to_u8
      dst[j &* 4 &+ 2] = (word.unsafe_shr(16) & 0xFF_u32).to_u8
      dst[j &* 4 &+ 3] = (word.unsafe_shr(24) & 0xFF_u32).to_u8
      j &+= 1
    end
    task_id &+= THREADS
  end
end

def spawn_worker(tid : Int32, buf : Pointer(UInt8), digests : Pointer(UInt8)) : Thread
  Thread.new { blake3_worker(tid, buf, digests) }
end

buf = Pointer(UInt8).malloc(CHUNK_BYTES)
i = 0_u64
while i < CHUNK_BYTES.to_u64
  buf[i] = (((i &* 31_u64 &+ 17_u64) ^ i.unsafe_shr(7)) & 0xFF_u64).to_u8
  i &+= 1_u64
end

digests = Pointer(UInt8).malloc(NUM_TASKS * 32)
threads = Array(Thread).new(THREADS) do |t|
  spawn_worker(t, buf, digests)
end
threads.each(&.join)

xor_d = Slice(UInt8).new(32, 0_u8)
fnv = 14695981039346656037_u64
t = 0
while t < NUM_TASKS
  k = 0
  while k < 32
    b = digests[t &* 32 &+ k]
    xor_d[k] ^= b
    fnv = (fnv ^ b.to_u64) &* 1099511628211_u64
    k &+= 1
  end
  t &+= 1
end

puts "RESULT=#{xor_d.hexstring}:#{fnv}"
