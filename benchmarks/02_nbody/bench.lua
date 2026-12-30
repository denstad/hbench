local sqrt = math.sqrt

local function advance(px, py, pz, vx, vy, vz, mass, n, dt)
  for i = 1, n do
    local bix, biy, biz = px[i], py[i], pz[i]
    local vix, viy, viz = vx[i], vy[i], vz[i]
    local mi_base = mass[i]
    for j = i + 1, n do
      local dx = bix - px[j]
      local dy = biy - py[j]
      local dz = biz - pz[j]
      local dist2 = dx * dx + dy * dy + dz * dz
      local dist = sqrt(dist2)
      local mag = dt / (dist2 * dist)
      local mj = mass[j] * mag
      local mi = mi_base * mag
      vix = vix - dx * mj
      viy = viy - dy * mj
      viz = viz - dz * mj
      vx[j] = vx[j] + dx * mi
      vy[j] = vy[j] + dy * mi
      vz[j] = vz[j] + dz * mi
    end
    vx[i], vy[i], vz[i] = vix, viy, viz
  end
  for i = 1, n do
    px[i] = px[i] + vx[i] * dt
    py[i] = py[i] + vy[i] * dt
    pz[i] = pz[i] + vz[i] * dt
  end
end

local function energy(px, py, pz, vx, vy, vz, mass, n)
  local e = 0.0
  for i = 1, n do
    local mi = mass[i]
    local vix, viy, viz = vx[i], vy[i], vz[i]
    e = e + 0.5 * mi * (vix * vix + viy * viy + viz * viz)
    local bix, biy, biz = px[i], py[i], pz[i]
    for j = i + 1, n do
      local dx = bix - px[j]
      local dy = biy - py[j]
      local dz = biz - pz[j]
      e = e - (mi * mass[j]) / sqrt(dx * dx + dy * dy + dz * dz)
    end
  end
  return e
end

local pi = 3.141592653589793
local solar = 4.0 * pi * pi
local days = 365.24

local px = { 0.0, 4.8414314424647209, 8.34336671824457987, 12.894369562139131, 15.3796971148509165 }
local py = { 0.0, -1.16032004402742839, 4.12479856412430479, -15.1111514016986312, -25.9193146099879641 }
local pz = { 0.0, -0.103622044471123109, -0.403523417114321381, -0.223307578892655734, 0.179258772950371181 }
local vx = {
  0.0,
  0.00166007664274403694 * days,
  -0.00276742510726862411 * days,
  0.00296460137564761618 * days,
  0.00268067772490389322 * days,
}
local vy = {
  0.0,
  0.00769901118419740425 * days,
  0.00499852801234917238 * days,
  0.0023784717395948095 * days,
  0.00162824170038242295 * days,
}
local vz = {
  0.0,
  -0.0000690460016972063023 * days,
  0.0000230417297573763929 * days,
  -0.0000296589568540237556 * days,
  -0.000095159225451971587 * days,
}
local mass = {
  solar,
  0.000954791938424326609 * solar,
  0.000285885980666130812 * solar,
  0.0000436624404335156298 * solar,
  0.0000515138902046611451 * solar,
}

local mpx, mpy, mpz = 0.0, 0.0, 0.0
for i = 1, 5 do
  mpx = mpx + vx[i] * mass[i]
  mpy = mpy + vy[i] * mass[i]
  mpz = mpz + vz[i] * mass[i]
end
vx[1] = -mpx / solar
vy[1] = -mpy / solar
vz[1] = -mpz / solar

for _ = 1, 20000000 do
  advance(px, py, pz, vx, vy, vz, mass, 5, 0.01)
end

local e = energy(px, py, pz, vx, vy, vz, mass, 5)
local scaled_f = e * 1000000000.0
local scaled = scaled_f < 0.0 and math.ceil(scaled_f - 0.5) or math.floor(scaled_f + 0.5)
io.write(string.format("RESULT=%d\n", scaled))
