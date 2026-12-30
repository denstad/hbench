FFT_N      = 262_144_i64
FFT_PASSES =      12_i64
PI         = 3.14159265358979323846

def fft_inplace(re : Pointer(Float64), im : Pointer(Float64), n : Int64) : Nil
  j = 0_i64
  i = 1_i64
  while i < n
    bit = n.unsafe_shr(1)
    while (j & bit) != 0_i64
      j ^= bit
      bit = bit.unsafe_shr(1)
    end
    j ^= bit
    if i < j
      tr = re[i]; re[i] = re[j]; re[j] = tr
      ti = im[i]; im[i] = im[j]; im[j] = ti
    end
    i &+= 1_i64
  end

  len = 2_i64
  while len <= n
    half = len.unsafe_shr(1)
    ang = -2.0 * PI / len.to_f64
    wlen_r = Math.cos(ang)
    wlen_i = Math.sin(ang)
    i = 0_i64
    while i < n
      wr = 1.0
      wi = 0.0
      k = 0_i64
      while k < half
        u = i &+ k
        v = u &+ half
        vr = re[v] * wr - im[v] * wi
        vi = re[v] * wi + im[v] * wr
        ur = re[u]
        ui = im[u]
        re[u] = ur + vr
        im[u] = ui + vi
        re[v] = ur - vr
        im[v] = ui - vi
        nwr = wr * wlen_r - wi * wlen_i
        nwi = wr * wlen_i + wi * wlen_r
        wr = nwr
        wi = nwi
        k &+= 1_i64
      end
      i &+= len
    end
    len = len.unsafe_shl(1)
  end
end

re = Pointer(Float64).malloc(FFT_N)
im = Pointer(Float64).malloc(FFT_N)

sum_r = 0.0
sum_i = 0.0
p = 0_i64
while p < FFT_PASSES
  i = 0_i64
  while i < FFT_N
    v1 = (i &* 73_i64 &+ p &* 31_i64 &+ 19_i64) & 1023_i64
    v2 = (i &* 19_i64 &+ p &* 97_i64 &+ 7_i64) & 1023_i64
    re[i] = (v1.to_f64 - 512.0) / 512.0
    im[i] = (v2.to_f64 - 512.0) / 1024.0
    i &+= 1_i64
  end
  fft_inplace(re, im, FFT_N)
  i = 0_i64
  while i < FFT_N
    sum_r += re[i]
    sum_i += im[i]
    i &+= 17_i64
  end
  p &+= 1_i64
end

qr = (sum_r * 100.0 + (sum_r < 0.0 ? -0.5 : 0.5)).to_i64
qi = (sum_i * 100.0 + (sum_i < 0.0 ? -0.5 : 0.5)).to_i64
puts "RESULT=#{qr}:#{qi}"
