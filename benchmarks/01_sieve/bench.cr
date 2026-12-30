def run_sieve(limit : UInt64) : {UInt64, UInt64}
  max_k = (limit &- 1_u64).unsafe_shr(1)
  nbytes = (max_k.unsafe_shr(3) &+ 1_u64).to_i64
  bits = Pointer(UInt8).malloc(nbytes)
  bits.clear(nbytes)

  k = 1_u64
  loop do
    p = k.unsafe_shl(1) &+ 1_u64
    break if p &* p > limit
    if (bits[k.unsafe_shr(3)].unsafe_shr(k & 7_u64) & 1_u8) == 0_u8
      j = (p &* p &- 1_u64).unsafe_shr(1)
      while j <= max_k
        bits[j.unsafe_shr(3)] |= 1_u8.unsafe_shl(j & 7_u64)
        j &+= p
      end
    end
    k &+= 1_u64
  end

  count = 1_u64
  xsum = 2_u64
  k = 1_u64
  while k <= max_k
    if (bits[k.unsafe_shr(3)].unsafe_shr(k & 7_u64) & 1_u8) == 0_u8
      count &+= 1_u64
      xsum ^= k.unsafe_shl(1) &+ 1_u64
    end
    k &+= 1_u64
  end

  {count, xsum}
end

count, xsum = run_sieve(100_000_000_u64)
puts "RESULT=#{count}:#{xsum}"
