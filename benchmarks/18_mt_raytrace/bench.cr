WIDTH   = 1024
HEIGHT  = 1024
AA      =    4
THREADS =   16

struct Vec3
  getter x : Float64
  getter y : Float64
  getter z : Float64

  def initialize(@x : Float64, @y : Float64, @z : Float64)
  end

  @[AlwaysInline]
  def +(o : Vec3) : Vec3
    Vec3.new(@x + o.x, @y + o.y, @z + o.z)
  end

  @[AlwaysInline]
  def -(o : Vec3) : Vec3
    Vec3.new(@x - o.x, @y - o.y, @z - o.z)
  end

  @[AlwaysInline]
  def *(s : Float64) : Vec3
    Vec3.new(@x * s, @y * s, @z * s)
  end

  @[AlwaysInline]
  def dot(o : Vec3) : Float64
    @x * o.x + @y * o.y + @z * o.z
  end

  @[AlwaysInline]
  def norm : Vec3
    inv = 1.0 / Math.sqrt(dot(self))
    self * inv
  end
end

struct Sphere
  getter center : Vec3
  getter radius : Float64
  getter color : Vec3
  getter refl : Float64

  def initialize(@center : Vec3, @radius : Float64, @color : Vec3, @refl : Float64)
  end
end

SPHERES = StaticArray[
  Sphere.new(Vec3.new(0.0, 0.0, -4.5), 1.0, Vec3.new(0.90, 0.25, 0.20), 0.35),
  Sphere.new(Vec3.new(-2.1, -0.2, -5.2), 0.8, Vec3.new(0.20, 0.85, 0.30), 0.25),
  Sphere.new(Vec3.new(2.0, 0.1, -5.0), 0.9, Vec3.new(0.20, 0.45, 0.95), 0.45),
  Sphere.new(Vec3.new(-0.8, 1.2, -6.2), 0.7, Vec3.new(0.95, 0.85, 0.20), 0.30),
  Sphere.new(Vec3.new(1.1, -0.4, -3.2), 0.45, Vec3.new(0.85, 0.30, 0.90), 0.50),
  Sphere.new(Vec3.new(-1.2, -0.55, -3.4), 0.35, Vec3.new(0.25, 0.90, 0.90), 0.40),
]

def intersect_scene(ro : Vec3, rd : Vec3) : {Bool, Float64, Vec3, Vec3, Float64}
  best_t = 1e30
  hit = false
  out_n = Vec3.new(0.0, 0.0, 0.0)
  out_col = Vec3.new(0.0, 0.0, 0.0)
  out_refl = 0.0
  sp = SPHERES.to_unsafe

  i = 0
  while i < 6
    sph = sp[i]
    oc = ro - sph.center
    b = oc.dot(rd)
    c = oc.dot(oc) - sph.radius * sph.radius
    disc = b * b - c
    if disc > 0.0
      s = Math.sqrt(disc)
      t = -b - s
      t = -b + s if t < 1e-4
      if t > 1e-4 && t < best_t
        best_t = t
        p = ro + rd * t
        out_n = (p - sph.center) * (1.0 / sph.radius)
        out_col = sph.color
        out_refl = sph.refl
        hit = true
      end
    end
    i &+= 1
  end

  if rd.y < -1e-6 || rd.y > 1e-6
    t = (-1.0 - ro.y) / rd.y
    if t > 1e-4 && t < best_t
      best_t = t
      p = ro + rd * t
      cx = (p.x * 1.5).floor.to_i32
      cz = (p.z * 1.5).floor.to_i32
      chk = (cx &+ cz) & 1
      out_n = Vec3.new(0.0, 1.0, 0.0)
      out_col = chk != 0 ? Vec3.new(0.85, 0.85, 0.85) : Vec3.new(0.20, 0.22, 0.26)
      out_refl = 0.20
      hit = true
    end
  end

  {hit, best_t, out_n, out_col, out_refl}
end

def in_shadow(p : Vec3, ldir : Vec3, max_d : Float64) : Bool
  sp = SPHERES.to_unsafe
  i = 0
  while i < 6
    sph = sp[i]
    oc = p - sph.center
    b = oc.dot(ldir)
    c = oc.dot(oc) - sph.radius * sph.radius
    disc = b * b - c
    if disc > 0.0
      s = Math.sqrt(disc)
      t = -b - s
      return true if t > 1e-4 && t < max_d
    end
    i &+= 1
  end
  false
end

def trace_ray(ro : Vec3, rd : Vec3) : Vec3
  light_pos = Vec3.new(4.0, 6.0, -1.0)
  accum = Vec3.new(0.0, 0.0, 0.0)
  weight = 1.0

  bounce = 0
  while bounce < 4
    hit, t, n, col, refl = intersect_scene(ro, rd)
    unless hit
      sky = 0.5 * (rd.y + 1.0)
      bg = Vec3.new(0.15 + 0.35 * sky, 0.25 + 0.45 * sky, 0.45 + 0.50 * sky)
      accum = accum + bg * weight
      break
    end

    p = ro + rd * t
    to_l = light_pos - p
    ldist = Math.sqrt(to_l.dot(to_l))
    ldir = to_l * (1.0 / ldist)

    diff = 0.0
    spec = 0.0
    unless in_shadow(p + n * 1e-4, ldir, ldist)
      ndl = n.dot(ldir)
      if ndl > 0.0
        diff = ndl
        hvec = (ldir - rd).norm
        ndh = n.dot(hvec)
        if ndh > 0.0
          p2 = ndh * ndh
          p4 = p2 * p2
          p8 = p4 * p4
          p16 = p8 * p8
          spec = p16 * p16 * 0.6
        end
      end
    end

    shade = 0.14 + 0.86 * diff
    local_c = Vec3.new(col.x * shade + spec, col.y * shade + spec, col.z * shade + spec)
    accum = accum + local_c * (weight * (1.0 - refl))
    weight *= refl
    break if weight < 0.01

    rdn = rd.dot(n)
    rd = (rd - n * (2.0 * rdn)).norm
    ro = p + n * 1e-4
    bounce &+= 1
  end
  accum
end

def raytrace_worker(tid : Int32, row_r : Pointer(Float64), row_g : Pointer(Float64), row_b : Pointer(Float64)) : Nil
  cam = Vec3.new(0.0, 0.35, 1.2)
  inv_aa = 1.0 / (AA * AA).to_f64

  y = tid
  while y < HEIGHT
    rr = 0.0
    rg = 0.0
    rb = 0.0
    x = 0
    while x < WIDTH
      pr = 0.0
      pg = 0.0
      pb = 0.0
      sy = 0
      while sy < AA
        v = 1.0 - 2.0 * (y.to_f64 + (sy.to_f64 + 0.5) / AA.to_f64) / HEIGHT.to_f64
        sx = 0
        while sx < AA
          u = 2.0 * (x.to_f64 + (sx.to_f64 + 0.5) / AA.to_f64) / WIDTH.to_f64 - 1.0
          rd = Vec3.new(u, v, -1.6).norm
          c = trace_ray(cam, rd)
          pr += c.x > 1.0 ? 1.0 : (c.x < 0.0 ? 0.0 : c.x)
          pg += c.y > 1.0 ? 1.0 : (c.y < 0.0 ? 0.0 : c.y)
          pb += c.z > 1.0 ? 1.0 : (c.z < 0.0 ? 0.0 : c.z)
          sx &+= 1
        end
        sy &+= 1
      end
      rr += pr * inv_aa
      rg += pg * inv_aa
      rb += pb * inv_aa
      x &+= 1
    end
    row_r[y] = rr
    row_g[y] = rg
    row_b[y] = rb
    y &+= THREADS
  end
end

def spawn_worker(tid : Int32, row_r : Pointer(Float64), row_g : Pointer(Float64), row_b : Pointer(Float64)) : Thread
  Thread.new { raytrace_worker(tid, row_r, row_g, row_b) }
end

rr = Pointer(Float64).malloc(HEIGHT)
rg = Pointer(Float64).malloc(HEIGHT)
rb = Pointer(Float64).malloc(HEIGHT)

threads = Array(Thread).new(THREADS) do |t|
  spawn_worker(t, rr, rg, rb)
end
threads.each(&.join)

sum_r = 0.0
sum_g = 0.0
sum_b = 0.0
y = 0
while y < HEIGHT
  sum_r += rr[y]
  sum_g += rg[y]
  sum_b += rb[y]
  y &+= 1
end

qr = (sum_r * 100.0 + 0.5).to_i64
qg = (sum_g * 100.0 + 0.5).to_i64
qb = (sum_b * 100.0 + 0.5).to_i64
puts "RESULT=#{qr}:#{qg}:#{qb}"
