MAT_N   = 1024_i64
THREADS =       16

def matmul_worker(r0 : Int64, r1 : Int64, a : Pointer(Float64), b : Pointer(Float64), c : Pointer(Float64)) : Nil
  n = MAT_N
  i = r0
  while i < r1
    ci = c + (i &* n)
    j = 0_i64
    while j < n
      ci[j] = 0.0
      j &+= 1_i64
    end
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
end

def spawn_worker(r0 : Int64, r1 : Int64, a : Pointer(Float64), b : Pointer(Float64), c : Pointer(Float64)) : Thread
  Thread.new { matmul_worker(r0, r1, a, b, c) }
end

n = MAT_N
nn = n &* n
a = Pointer(Float64).malloc(nn)
b = Pointer(Float64).malloc(nn)
c = Pointer(Float64).malloc(nn)

i = 0_i64
while i < n
  row = i &* n
  j = 0_i64
  while j < n
    a[row &+ j] = (((i &* 131_i64 &+ j &* 17_i64) & 1023_i64).to_f64 - 512.0) / 512.0
    b[row &+ j] = (((i &* 37_i64 &+ j &* 97_i64) & 1023_i64).to_f64 - 512.0) / 512.0
    j &+= 1_i64
  end
  i &+= 1_i64
end

rows_per = n // THREADS.to_i64
threads = Array(Thread).new(THREADS) do |t|
  r0 = t.to_i64 &* rows_per
  spawn_worker(r0, r0 &+ rows_per, a, b, c)
end
threads.each(&.join)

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
puts "RESULT=#{tr}:#{sp}"
