struct Body
  property x : Float64
  property y : Float64
  property z : Float64
  property vx : Float64
  property vy : Float64
  property vz : Float64
  property mass : Float64

  def initialize(@x, @y, @z, @vx, @vy, @vz, @mass)
  end
end

def advance(bodies : Pointer(Body), n : Int32, dt : Float64) : Nil
  i = 0
  while i < n
    bi = bodies[i]
    j = i &+ 1
    while j < n
      bj = bodies[j]
      dx = bi.x - bj.x
      dy = bi.y - bj.y
      dz = bi.z - bj.z
      dist2 = dx * dx + dy * dy + dz * dz
      dist = Math.sqrt(dist2)
      mag = dt / (dist2 * dist)
      mj = bj.mass * mag
      mi = bi.mass * mag
      bi.vx -= dx * mj
      bi.vy -= dy * mj
      bi.vz -= dz * mj
      bj.vx += dx * mi
      bj.vy += dy * mi
      bj.vz += dz * mi
      bodies[j] = bj
      j &+= 1
    end
    bodies[i] = bi
    i &+= 1
  end

  i = 0
  while i < n
    bi = bodies[i]
    bi.x += bi.vx * dt
    bi.y += bi.vy * dt
    bi.z += bi.vz * dt
    bodies[i] = bi
    i &+= 1
  end
end

def energy(bodies : Pointer(Body), n : Int32) : Float64
  e = 0.0
  i = 0
  while i < n
    bi = bodies[i]
    e += 0.5 * bi.mass * (bi.vx * bi.vx + bi.vy * bi.vy + bi.vz * bi.vz)
    j = i &+ 1
    while j < n
      bj = bodies[j]
      dx = bi.x - bj.x
      dy = bi.y - bj.y
      dz = bi.z - bj.z
      e -= (bi.mass * bj.mass) / Math.sqrt(dx * dx + dy * dy + dz * dz)
      j &+= 1
    end
    i &+= 1
  end
  e
end

pi = 3.141592653589793
solar = 4.0 * pi * pi
days = 365.24

bs = StaticArray[
  Body.new(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, solar),
  Body.new(
    4.8414314424647209, -1.16032004402742839, -0.103622044471123109,
    0.00166007664274403694 * days, 0.00769901118419740425 * days, -0.0000690460016972063023 * days,
    0.000954791938424326609 * solar
  ),
  Body.new(
    8.34336671824457987, 4.12479856412430479, -0.403523417114321381,
    -0.00276742510726862411 * days, 0.00499852801234917238 * days, 0.0000230417297573763929 * days,
    0.000285885980666130812 * solar
  ),
  Body.new(
    12.894369562139131, -15.1111514016986312, -0.223307578892655734,
    0.00296460137564761618 * days, 0.0023784717395948095 * days, -0.0000296589568540237556 * days,
    0.0000436624404335156298 * solar
  ),
  Body.new(
    15.3796971148509165, -25.9193146099879641, 0.179258772950371181,
    0.00268067772490389322 * days, 0.00162824170038242295 * days, -0.000095159225451971587 * days,
    0.0000515138902046611451 * solar
  ),
]

ptr = bs.to_unsafe
px = 0.0
py = 0.0
pz = 0.0
5.times do |i|
  px += ptr[i].vx * ptr[i].mass
  py += ptr[i].vy * ptr[i].mass
  pz += ptr[i].vz * ptr[i].mass
end
b0 = ptr[0]
b0.vx = -px / solar
b0.vy = -py / solar
b0.vz = -pz / solar
ptr[0] = b0

step = 0_i64
while step < 20_000_000_i64
  advance(ptr, 5, 0.01)
  step &+= 1_i64
end

e = energy(ptr, 5)
scaled = (e * 1_000_000_000.0 + (e < 0.0 ? -0.5 : 0.5)).to_i64
puts "RESULT=#{scaled}"
