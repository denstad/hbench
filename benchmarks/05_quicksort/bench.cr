def insertion_sort(a : Pointer(UInt64), lo : Int64, hi : Int64) : Nil
  i = lo &+ 1_i64
  while i <= hi
    key = a[i]
    j = i
    while j > lo && a[j &- 1_i64] > key
      a[j] = a[j &- 1_i64]
      j &-= 1_i64
    end
    a[j] = key
    i &+= 1_i64
  end
end

def quicksort(a : Pointer(UInt64), n : Int64) : Nil
  return if n <= 1_i64
  stack_lo = uninitialized Int64[128]
  stack_hi = uninitialized Int64[128]
  sp = 0
  stack_lo[sp] = 0_i64
  stack_hi[sp] = n &- 1_i64
  sp &+= 1

  while sp > 0
    sp &-= 1
    lo = stack_lo[sp]
    hi = stack_hi[sp]

    while hi > lo
      if hi &- lo <= 16_i64
        insertion_sort(a, lo, hi)
        break
      end
      mid = lo &+ (hi &- lo).unsafe_shr(1)
      if a[mid] < a[lo]
        t = a[lo]; a[lo] = a[mid]; a[mid] = t
      end
      if a[hi] < a[lo]
        t = a[lo]; a[lo] = a[hi]; a[hi] = t
      end
      if a[hi] < a[mid]
        t = a[mid]; a[mid] = a[hi]; a[hi] = t
      end
      pivot = a[mid]

      i = lo
      j = hi
      loop do
        while a[i] < pivot
          i &+= 1_i64
        end
        while a[j] > pivot
          j &-= 1_i64
        end
        break if i >= j
        t = a[i]
        a[i] = a[j]
        a[j] = t
        i &+= 1_i64
        j &-= 1_i64
      end

      if j &- lo < hi &- (j &+ 1_i64)
        if j &+ 1_i64 < hi
          stack_lo[sp] = j &+ 1_i64
          stack_hi[sp] = hi
          sp &+= 1
        end
        hi = j
      else
        if lo < j
          stack_lo[sp] = lo
          stack_hi[sp] = j
          sp &+= 1
        end
        lo = j &+ 1_i64
      end
    end
  end
end

n = 2_000_000_i64
a = Pointer(UInt64).malloc(n)

s = 0x123456789ABCDEF0_u64
i = 0_i64
while i < n
  s &+= 0x9E3779B97F4A7C15_u64
  z = s
  z = (z ^ z.unsafe_shr(30)) &* 0xBF58476D1CE4E5B9_u64
  z = (z ^ z.unsafe_shr(27)) &* 0x94D049BB133111EB_u64
  a[i] = z ^ z.unsafe_shr(31)
  i &+= 1_i64
end

quicksort(a, n)

ok = 1
i = 1_i64
while i < n
  if a[i &- 1_i64] > a[i]
    ok = 0
    break
  end
  i &+= 1_i64
end

puts "RESULT=#{ok}:#{a[0]}:#{a[n.unsafe_shr(1)]}:#{a[n &- 1_i64]}"
