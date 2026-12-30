@[AlwaysInline]
def mix64(x : UInt64) : UInt64
  x &+= 0x9E3779B97F4A7C15_u64
  x = (x ^ x.unsafe_shr(30)) &* 0xBF58476D1CE4E5B9_u64
  x = (x ^ x.unsafe_shr(27)) &* 0x94D049BB133111EB_u64
  x ^ x.unsafe_shr(31)
end

class FastHashMap
  getter count : UInt64

  @keys : Pointer(UInt64)
  @vals : Pointer(UInt64)
  @states : Pointer(UInt8)
  @cap : Int64
  @used : Int64

  def initialize(cap : Int64)
    @keys = Pointer(UInt64).malloc(cap)
    @vals = Pointer(UInt64).malloc(cap)
    @states = Pointer(UInt8).malloc(cap)
    @states.clear(cap)
    @cap = cap
    @count = 0_u64
    @used = 0_i64
  end

  private def rehash(new_cap : Int64) : Nil
    ok = @keys
    ov = @vals
    os = @states
    ocap = @cap
    @keys = Pointer(UInt64).malloc(new_cap)
    @vals = Pointer(UInt64).malloc(new_cap)
    @states = Pointer(UInt8).malloc(new_cap)
    @states.clear(new_cap)
    @cap = new_cap
    @count = 0_u64
    @used = 0_i64

    i = 0_i64
    while i < ocap
      if os[i] == 1_u8
        put(ok[i], ov[i])
      end
      i &+= 1_i64
    end
  end

  def put(key : UInt64, val : UInt64) : Nil
    if (@used &+ 1_i64) &* 10_i64 >= @cap &* 7_i64
      next_cap = (@count.to_i64 &* 2_i64 < @cap) ? @cap : (@cap &* 2_i64)
      rehash(next_cap)
    end
    mask = @cap &- 1_i64
    idx = (mix64(key) & mask.to_u64).to_i64
    first_tomb = -1_i64
    loop do
      st = @states[idx]
      if st == 0_u8
        target = first_tomb != -1_i64 ? first_tomb : idx
        @used &+= 1_i64 if first_tomb == -1_i64
        @keys[target] = key
        @vals[target] = val
        @states[target] = 1_u8
        @count &+= 1_u64
        return
      end
      if st == 1_u8 && @keys[idx] == key
        @vals[idx] = val
        return
      end
      if st == 2_u8 && first_tomb == -1_i64
        first_tomb = idx
      end
      idx = (idx &+ 1_i64) & mask
    end
  end

  def get(key : UInt64) : UInt64?
    mask = @cap &- 1_i64
    idx = (mix64(key) & mask.to_u64).to_i64
    loop do
      st = @states[idx]
      return nil if st == 0_u8
      return @vals[idx] if st == 1_u8 && @keys[idx] == key
      idx = (idx &+ 1_i64) & mask
    end
  end

  def delete(key : UInt64) : Bool
    mask = @cap &- 1_i64
    idx = (mix64(key) & mask.to_u64).to_i64
    loop do
      st = @states[idx]
      return false if st == 0_u8
      if st == 1_u8 && @keys[idx] == key
        @states[idx] = 2_u8
        @count &-= 1_u64
        return true
      end
      idx = (idx &+ 1_i64) & mask
    end
  end
end

m = FastHashMap.new(16_i64)

i = 0_u64
while i < 1_500_000_u64
  m.put(mix64(i &+ 1_u64), i &* 3_u64 &+ 7_u64)
  i &+= 1_u64
end

i = 0_u64
while i < 500_000_u64
  m.delete(mix64(i &+ 1_u64))
  i &+= 1_u64
end

i = 1_500_000_u64
while i < 2_000_000_u64
  m.put(mix64(i &+ 1_u64), i &* 3_u64 &+ 7_u64)
  i &+= 1_u64
end

found = 0_u64
vsum = 0_u64
i = 0_u64
while i < 2_000_000_u64
  if v = m.get(mix64(i &+ 1_u64))
    found &+= 1_u64
    vsum &+= v
  end
  i &+= 1_u64
end

puts "RESULT=#{m.count}:#{found}:#{vsum}"
