WIDTH    = 4096_i64
HEIGHT   = 4096_i64
MAX_ITER =      256
THREADS  =       16

def mandelbrot_worker(
  tid : Int32,
  img : Pointer(UInt8),
  out_inside : Pointer(UInt64),
  out_iters : Pointer(UInt64),
  out_hash : Pointer(UInt64)
) : Nil
  row_bytes = WIDTH.unsafe_shr(3)
  inv_w = 2.0 / WIDTH.to_f64
  inv_h = 2.0 / HEIGHT.to_f64
  inside = 0_u64
  total_iters = 0_u64
  xor_hash = 0_u64

  y = tid.to_i64
  while y < HEIGHT
    ci = y.to_f64 * inv_h - 1.0
    row = img + (y &* row_bytes)
    byte_acc = 0_u8
    rh = 14695981039346656037_u64 ^ ((y.to_u64 &+ 1_u64) &* 0x9E3779B97F4A7C15_u64)
    x = 0_i64
    while x < WIDTH
      cr = x.to_f64 * inv_w - 1.5
      zr = 0.0
      zi = 0.0
      iter = 0
      while iter < MAX_ITER
        zr2 = zr * zr
        zi2 = zi * zi
        break if zr2 + zi2 > 4.0
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        iter &+= 1
      end
      total_iters &+= iter.to_u64
      byte_acc = byte_acc.unsafe_shl(1)
      if iter == MAX_ITER
        byte_acc |= 1_u8
        inside &+= 1_u64
      end
      if (x & 7_i64) == 7_i64
        row[x.unsafe_shr(3)] = byte_acc
        rh = (rh ^ byte_acc.to_u64) &* 1099511628211_u64
        byte_acc = 0_u8
      end
      x &+= 1_i64
    end
    xor_hash ^= rh
    y &+= THREADS.to_i64
  end

  out_inside[tid] = inside
  out_iters[tid] = total_iters
  out_hash[tid] = xor_hash
end

def spawn_worker(
  tid : Int32,
  img : Pointer(UInt8),
  out_inside : Pointer(UInt64),
  out_iters : Pointer(UInt64),
  out_hash : Pointer(UInt64)
) : Thread
  Thread.new { mandelbrot_worker(tid, img, out_inside, out_iters, out_hash) }
end

total = WIDTH.unsafe_shr(3) &* HEIGHT
img = Pointer(UInt8).malloc(total)
out_inside = Pointer(UInt64).malloc(THREADS)
out_iters = Pointer(UInt64).malloc(THREADS)
out_hash = Pointer(UInt64).malloc(THREADS)

threads = Array(Thread).new(THREADS) do |t|
  spawn_worker(t, img, out_inside, out_iters, out_hash)
end

inside = 0_u64
iters = 0_u64
hash = 0_u64
THREADS.times do |t|
  threads[t].join
  inside &+= out_inside[t]
  iters &+= out_iters[t]
  hash ^= out_hash[t]
end

puts "RESULT=#{inside}:#{iters}:#{hash}"
