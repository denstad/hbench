K = StaticArray[
  0x428a2f98_u32, 0x71374491_u32, 0xb5c0fbcf_u32, 0xe9b5dba5_u32,
  0x3956c25b_u32, 0x59f111f1_u32, 0x923f82a4_u32, 0xab1c5ed5_u32,
  0xd807aa98_u32, 0x12835b01_u32, 0x243185be_u32, 0x550c7dc3_u32,
  0x72be5d74_u32, 0x80deb1fe_u32, 0x9bdc06a7_u32, 0xc19bf174_u32,
  0xe49b69c1_u32, 0xefbe4786_u32, 0x0fc19dc6_u32, 0x240ca1cc_u32,
  0x2de92c6f_u32, 0x4a7484aa_u32, 0x5cb0a9dc_u32, 0x76f988da_u32,
  0x983e5152_u32, 0xa831c66d_u32, 0xb00327c8_u32, 0xbf597fc7_u32,
  0xc6e00bf3_u32, 0xd5a79147_u32, 0x06ca6351_u32, 0x14292967_u32,
  0x27b70a85_u32, 0x2e1b2138_u32, 0x4d2c6dfc_u32, 0x53380d13_u32,
  0x650a7354_u32, 0x766a0abb_u32, 0x81c2c92e_u32, 0x92722c85_u32,
  0xa2bfe8a1_u32, 0xa81a664b_u32, 0xc24b8b70_u32, 0xc76c51a3_u32,
  0xd192e819_u32, 0xd6990624_u32, 0xf40e3585_u32, 0x106aa070_u32,
  0x19a4c116_u32, 0x1e376c08_u32, 0x2748774c_u32, 0x34b0bcb5_u32,
  0x391c0cb3_u32, 0x4ed8aa4a_u32, 0x5b9cca4f_u32, 0x682e6ff3_u32,
  0x748f82ee_u32, 0x78a5636f_u32, 0x84c87814_u32, 0x8cc70208_u32,
  0x90befffa_u32, 0xa4506ceb_u32, 0xbef9a3f7_u32, 0xc67178f2_u32,
]

@[AlwaysInline]
def rotr32(x : UInt32, n : Int32) : UInt32
  x.unsafe_shr(n) | x.unsafe_shl(32 &- n)
end

class Sha256
  @h : StaticArray(UInt32, 8)
  @buf : StaticArray(UInt8, 64)
  @buf_len : Int64
  @total_len : UInt64

  def initialize
    @h = StaticArray[
      0x6a09e667_u32, 0xbb67ae85_u32, 0x3c6ef372_u32, 0xa54ff53a_u32,
      0x510e527f_u32, 0x9b05688c_u32, 0x1f83d9ab_u32, 0x5be0cd19_u32,
    ]
    @buf = StaticArray(UInt8, 64).new(0_u8)
    @buf_len = 0_i64
    @total_len = 0_u64
  end

  def compress(blk : Pointer(UInt8)) : Nil
    w = uninitialized UInt32[64]
    wp = w.to_unsafe
    kp = K.to_unsafe

    i = 0
    while i < 16
      j = i.unsafe_shl(2)
      wp[i] = blk[j].to_u32.unsafe_shl(24) |
              blk[j &+ 1].to_u32.unsafe_shl(16) |
              blk[j &+ 2].to_u32.unsafe_shl(8) |
              blk[j &+ 3].to_u32
      i &+= 1
    end
    while i < 64
      w15 = wp[i &- 15]
      w2 = wp[i &- 2]
      s0 = rotr32(w15, 7) ^ rotr32(w15, 18) ^ w15.unsafe_shr(3)
      s1 = rotr32(w2, 17) ^ rotr32(w2, 19) ^ w2.unsafe_shr(10)
      wp[i] = wp[i &- 16] &+ s0 &+ wp[i &- 7] &+ s1
      i &+= 1
    end

    a = @h[0]; b = @h[1]; c = @h[2]; d = @h[3]
    e = @h[4]; f = @h[5]; g = @h[6]; h = @h[7]

    i = 0
    while i < 64
      s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
      ch = (e & f) ^ ((~e) & g)
      t1 = h &+ s1 &+ ch &+ kp[i] &+ wp[i]
      s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
      maj = (a & b) ^ (a & c) ^ (b & c)
      t2 = s0 &+ maj
      h = g; g = f; f = e; e = d &+ t1
      d = c; c = b; b = a; a = t1 &+ t2
      i &+= 1
    end

    @h[0] &+= a; @h[1] &+= b; @h[2] &+= c; @h[3] &+= d
    @h[4] &+= e; @h[5] &+= f; @h[6] &+= g; @h[7] &+= h
  end

  def update(data : Pointer(UInt8), len : Int64) : Nil
    @total_len &+= len.to_u64
    off = 0_i64
    if @buf_len > 0_i64
      need = 64_i64 &- @buf_len
      take = len < need ? len : need
      (@buf.to_unsafe + @buf_len).copy_from(data, take)
      @buf_len &+= take
      off &+= take
      if @buf_len == 64_i64
        compress(@buf.to_unsafe)
        @buf_len = 0_i64
      end
    end
    while off &+ 64_i64 <= len
      compress(data + off)
      off &+= 64_i64
    end
    if off < len
      rem = len &- off
      (@buf.to_unsafe + @buf_len).copy_from(data + off, rem)
      @buf_len &+= rem
    end
  end

  def finish : Slice(UInt8)
    bits = @total_len &* 8_u64
    @buf[@buf_len] = 0x80_u8
    @buf_len &+= 1_i64
    if @buf_len > 56_i64
      while @buf_len < 64_i64
        @buf[@buf_len] = 0_u8
        @buf_len &+= 1_i64
      end
      compress(@buf.to_unsafe)
      @buf_len = 0_i64
    end
    while @buf_len < 56_i64
      @buf[@buf_len] = 0_u8
      @buf_len &+= 1_i64
    end
    i = 0
    while i < 8
      @buf[56 &+ i] = (bits.unsafe_shr(56 &- i &* 8) & 0xFF_u64).to_u8
      i &+= 1
    end
    compress(@buf.to_unsafe)

    out = Slice(UInt8).new(32, 0_u8)
    i = 0
    while i < 8
      w = @h[i]
      out[i &* 4] = w.unsafe_shr(24).to_u8
      out[i &* 4 &+ 1] = (w.unsafe_shr(16) & 0xFF_u32).to_u8
      out[i &* 4 &+ 2] = (w.unsafe_shr(8) & 0xFF_u32).to_u8
      out[i &* 4 &+ 3] = (w & 0xFF_u32).to_u8
      i &+= 1
    end
    out
  end
end

chunk_len = 1_048_576_i64
chunk = Pointer(UInt8).malloc(chunk_len)
i = 0_u64
while i < chunk_len.to_u64
  chunk[i] = (((i &* 31_u64 &+ 17_u64) ^ i.unsafe_shr(7)) & 0xFF_u64).to_u8
  i &+= 1_u64
end

st = Sha256.new
128.times do
  st.update(chunk, chunk_len)
end
digest = st.finish
puts "RESULT=#{digest.hexstring}"
