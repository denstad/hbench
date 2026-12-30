local sqrt = math.sqrt
local floor = math.floor

local WIDTH = 1024
local HEIGHT = 1024
local AA = 4
local THREADS = 16

local scx = { 0.0, -2.1, 2.0, -0.8, 1.1, -1.2 }
local scy = { 0.0, -0.2, 0.1, 1.2, -0.4, -0.55 }
local scz = { -4.5, -5.2, -5.0, -6.2, -3.2, -3.4 }
local sr2 = { 1.0, 0.64, 0.81, 0.49, 0.2025, 0.1225 }
local sinvr = { 1.0 / 1.0, 1.0 / 0.8, 1.0 / 0.9, 1.0 / 0.7, 1.0 / 0.45, 1.0 / 0.35 }
local scolr = { 0.90, 0.20, 0.20, 0.95, 0.85, 0.25 }
local scolg = { 0.25, 0.85, 0.45, 0.85, 0.30, 0.90 }
local scolb = { 0.20, 0.30, 0.95, 0.20, 0.90, 0.90 }
local srefl = { 0.35, 0.25, 0.45, 0.30, 0.50, 0.40 }

local function intersect_scene(rox, roy, roz, rdx, rdy, rdz)
  local best_t = 1e30
  local hit = false
  local nx, ny, nz = 0.0, 0.0, 0.0
  local cr, cg, cb = 0.0, 0.0, 0.0
  local refl = 0.0

  for i = 1, 6 do
    local cx, cy, cz = scx[i], scy[i], scz[i]
    local ocx, ocy, ocz = rox - cx, roy - cy, roz - cz
    local b = ocx * rdx + ocy * rdy + ocz * rdz
    local c = ocx * ocx + ocy * ocy + ocz * ocz - sr2[i]
    local disc = b * b - c
    if disc > 0.0 then
      local s = sqrt(disc)
      local t = -b - s
      if t < 1e-4 then
        t = -b + s
      end
      if t > 1e-4 and t < best_t then
        best_t = t
        local invr = sinvr[i]
        nx = (rox + rdx * t - cx) * invr
        ny = (roy + rdy * t - cy) * invr
        nz = (roz + rdz * t - cz) * invr
        cr, cg, cb = scolr[i], scolg[i], scolb[i]
        refl = srefl[i]
        hit = true
      end
    end
  end

  if rdy < -1e-6 or rdy > 1e-6 then
    local t = (-1.0 - roy) / rdy
    if t > 1e-4 and t < best_t then
      best_t = t
      local px = rox + rdx * t
      local pz = roz + rdz * t
      local chk = (floor(px * 1.5) + floor(pz * 1.5)) & 1
      nx, ny, nz = 0.0, 1.0, 0.0
      if chk ~= 0 then
        cr, cg, cb = 0.85, 0.85, 0.85
      else
        cr, cg, cb = 0.20, 0.22, 0.26
      end
      refl = 0.20
      hit = true
    end
  end

  return hit, best_t, nx, ny, nz, cr, cg, cb, refl
end

local function in_shadow(px, py, pz, ldx, ldy, ldz, max_d)
  for i = 1, 6 do
    local ocx, ocy, ocz = px - scx[i], py - scy[i], pz - scz[i]
    local b = ocx * ldx + ocy * ldy + ocz * ldz
    local c = ocx * ocx + ocy * ocy + ocz * ocz - sr2[i]
    local disc = b * b - c
    if disc > 0.0 then
      local t = -b - sqrt(disc)
      if t > 1e-4 and t < max_d then
        return true
      end
    end
  end
  return false
end

local function trace_ray(rox, roy, roz, rdx, rdy, rdz)
  local ar, ag, ab = 0.0, 0.0, 0.0
  local weight = 1.0

  for _ = 1, 4 do
    local hit, t, nx, ny, nz, cr, cg, cb, refl = intersect_scene(rox, roy, roz, rdx, rdy, rdz)
    if not hit then
      local sky = 0.5 * (rdy + 1.0)
      ar = ar + (0.15 + 0.35 * sky) * weight
      ag = ag + (0.25 + 0.45 * sky) * weight
      ab = ab + (0.45 + 0.50 * sky) * weight
      break
    end

    local px = rox + rdx * t
    local py = roy + rdy * t
    local pz = roz + rdz * t
    local tlx = 4.0 - px
    local tly = 6.0 - py
    local tlz = -1.0 - pz
    local ldist = sqrt(tlx * tlx + tly * tly + tlz * tlz)
    local inv_ld = 1.0 / ldist
    local ldx, ldy, ldz = tlx * inv_ld, tly * inv_ld, tlz * inv_ld

    local diff = 0.0
    local spec = 0.0
    if not in_shadow(px + nx * 1e-4, py + ny * 1e-4, pz + nz * 1e-4, ldx, ldy, ldz, ldist) then
      local ndl = nx * ldx + ny * ldy + nz * ldz
      if ndl > 0.0 then
        diff = ndl
        local hx, hy, hz = ldx - rdx, ldy - rdy, ldz - rdz
        local inv_h = 1.0 / sqrt(hx * hx + hy * hy + hz * hz)
        local ndh = (nx * hx + ny * hy + nz * hz) * inv_h
        if ndh > 0.0 then
          local p2 = ndh * ndh
          local p4 = p2 * p2
          local p8 = p4 * p4
          local p16 = p8 * p8
          spec = p16 * p16 * 0.6
        end
      end
    end

    local shade = 0.14 + 0.86 * diff
    local w_local = weight * (1.0 - refl)
    ar = ar + (cr * shade + spec) * w_local
    ag = ag + (cg * shade + spec) * w_local
    ab = ab + (cb * shade + spec) * w_local

    weight = weight * refl
    if weight < 0.01 then
      break
    end

    local rdn2 = 2.0 * (rdx * nx + rdy * ny + rdz * nz)
    local rx, ry, rz = rdx - nx * rdn2, rdy - ny * rdn2, rdz - nz * rdn2
    local inv_r = 1.0 / sqrt(rx * rx + ry * ry + rz * rz)
    rdx, rdy, rdz = rx * inv_r, ry * inv_r, rz * inv_r
    rox, roy, roz = px + nx * 1e-4, py + ny * 1e-4, pz + nz * 1e-4
  end

  return ar, ag, ab
end

local function run_worker(tid)
  local inv_aa = 1.0 / (AA * AA)
  local out = {}
  local oi = 0

  for y = tid, HEIGHT - 1, THREADS do
    local rr, rg, rb = 0.0, 0.0, 0.0
    for x = 0, WIDTH - 1 do
      local pr, pg, pb = 0.0, 0.0, 0.0
      for sy = 0, AA - 1 do
        local v = 1.0 - 2.0 * (y + (sy + 0.5) / AA) / HEIGHT
        local v2 = v * v + 2.56
        for sx = 0, AA - 1 do
          local u = 2.0 * (x + (sx + 0.5) / AA) / WIDTH - 1.0
          local inv_d = 1.0 / sqrt(u * u + v2)
          local r, g, b = trace_ray(0.0, 0.35, 1.2, u * inv_d, v * inv_d, -1.6 * inv_d)
          if r > 1.0 then r = 1.0 elseif r < 0.0 then r = 0.0 end
          if g > 1.0 then g = 1.0 elseif g < 0.0 then g = 0.0 end
          if b > 1.0 then b = 1.0 elseif b < 0.0 then b = 0.0 end
          pr = pr + r
          pg = pg + g
          pb = pb + b
        end
      end
      rr = rr + pr * inv_aa
      rg = rg + pg * inv_aa
      rb = rb + pb * inv_aa
    end
    oi = oi + 1
    out[oi] = string.format("%d %.17g %.17g %.17g\n", y, rr, rg, rb)
  end

  io.write(table.concat(out))
end

if arg[1] == "--worker" then
  run_worker(tonumber(arg[2]))
  return
end

local script = "'" .. arg[0]:gsub("'", "'\\''") .. "'"
local pipes = table.create(THREADS)
for t = 0, THREADS - 1 do
  pipes[t + 1] = assert(io.popen(string.format("lua %s --worker %d", script, t), "r"))
end

local row_r = table.create(HEIGHT)
local row_g = table.create(HEIGHT)
local row_b = table.create(HEIGHT)

for t = 1, THREADS do
  local p = pipes[t]
  for line in p:lines() do
    local y, r, g, b = line:match("(%d+)%s+(%S+)%s+(%S+)%s+(%S+)")
    if y then
      local idx = tonumber(y) + 1
      row_r[idx] = tonumber(r)
      row_g[idx] = tonumber(g)
      row_b[idx] = tonumber(b)
    end
  end
  p:close()
end

local sum_r, sum_g, sum_b = 0.0, 0.0, 0.0
for y = 1, HEIGHT do
  sum_r = sum_r + row_r[y]
  sum_g = sum_g + row_g[y]
  sum_b = sum_b + row_b[y]
end

local qr = floor(sum_r * 100.0 + 0.5)
local qg = floor(sum_g * 100.0 + 0.5)
local qb = floor(sum_b * 100.0 + 0.5)
io.write(string.format("RESULT=%d:%d:%d\n", qr, qg, qb))
