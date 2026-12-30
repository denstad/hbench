def run_matmul(n : Int64) : {Int64, Int64}
  nn = n &* n
  a = Pointer(Float64).malloc(nn)
  b = Pointer(Float64).malloc(nn)
  c = Pointer(Float64).malloc(nn)
  c.clear(nn)

  i = 0_i64
  while i < n
    j = 0_i64
    row = i &* n
    while j < n
      a[row &+ j] = (((i &* 131_i64 &+ j &* 17_i64) & 1023_i64).to_f64 - 512.0) / 512.0
      b[row &+ j] = (((i &* 37_i64 &+ j &* 97_i64) & 1023_i64).to_f64 - 512.0) / 512.0
      j &+= 1_i64
    end
    i &+= 1_i64
  end

  i = 0_i64
  while i < n
    ci = c + (i &* n)
    ai = a + (i &* n)
    k = 0_i64
    while k < n
      aik = ai[k]
      bk = b + (k &* n)
      j = 0_i64
      while j < n
        ci[j] += aik * bk[j]
        j &+= 1_i64
      end
      k &+= 1_i64
    end
    i &+= 1_i64
  end

  trace = 0.0
  i = 0_i64
  while i < n
    trace += c[i &* n &+ i]
    i &+= 1_i64
  end

  sample = 0.0
  idx = 0_i64
  while idx < nn
    sample += c[idx]
    idx &+= 7_i64
  end

  tr = (trace * 1_000_000.0 + (trace < 0.0 ? -0.5 : 0.5)).to_i64
  sp = (sample * 1_000_000.0 + (sample < 0.0 ? -0.5 : 0.5)).to_i64
  {tr, sp}
end

tr, sp = run_matmul(512_i64)
puts "RESULT=#{tr}:#{sp}"
