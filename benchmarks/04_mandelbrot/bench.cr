def run_mandelbrot(w : Int64, h : Int64, max_iter : Int32) : {UInt64, UInt64}
  row_bytes = w.unsafe_shr(3)
  total = row_bytes &* h
  img = Pointer(UInt8).malloc(total)
  img.clear(total)

  inside = 0_u64
  inv_w = 2.0 / w.to_f64
  inv_h = 2.0 / h.to_f64

  y = 0_i64
  while y < h
    ci = y.to_f64 * inv_h - 1.0
    row = img + (y &* row_bytes)
    byte_acc = 0_u8
    x = 0_i64
    while x < w
      cr = x.to_f64 * inv_w - 1.5
      zr = 0.0
      zi = 0.0
      iter = 0
      while iter < max_iter
        zr2 = zr * zr
        zi2 = zi * zi
        break if zr2 + zi2 > 4.0
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        iter &+= 1
      end
      byte_acc = byte_acc.unsafe_shl(1)
      if iter == max_iter
        byte_acc |= 1_u8
        inside &+= 1_u64
      end
      if (x & 7_i64) == 7_i64
        row[x.unsafe_shr(3)] = byte_acc
        byte_acc = 0_u8
      end
      x &+= 1_i64
    end
    y &+= 1_i64
  end

  hash = 14695981039346656037_u64
  i = 0_i64
  while i < total
    hash = (hash ^ img[i].to_u64) &* 1099511628211_u64
    i &+= 1_i64
  end

  {inside, hash}
end

inside, hash = run_mandelbrot(2048_i64, 2048_i64, 256)
puts "RESULT=#{inside}:#{hash}"
