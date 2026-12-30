import std/math
import std/typedthreads

const
  Width = 1024
  Height = 1024
  Aa = 4
  Threads = 16

type
  Vec3 = object
    x, y, z: float64

  Sphere = object
    center: Vec3
    radius: float64
    color: Vec3
    refl: float64

proc vadd(a, b: Vec3): Vec3 {.inline.} = Vec3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z)
proc vsub(a, b: Vec3): Vec3 {.inline.} = Vec3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z)
proc vmul(a: Vec3, s: float64): Vec3 {.inline.} = Vec3(x: a.x * s, y: a.y * s, z: a.z * s)
proc vdot(a, b: Vec3): float64 {.inline.} = a.x * b.x + a.y * b.y + a.z * b.z
proc vnorm(a: Vec3): Vec3 {.inline.} = vmul(a, 1.0 / sqrt(vdot(a, a)))

const Spheres: array[6, Sphere] = [
  Sphere(center: Vec3(x:  0.0, y:  0.0,  z: -4.5), radius: 1.0,  color: Vec3(x: 0.90, y: 0.25, z: 0.20), refl: 0.35),
  Sphere(center: Vec3(x: -2.1, y: -0.2,  z: -5.2), radius: 0.8,  color: Vec3(x: 0.20, y: 0.85, z: 0.30), refl: 0.25),
  Sphere(center: Vec3(x:  2.0, y:  0.1,  z: -5.0), radius: 0.9,  color: Vec3(x: 0.20, y: 0.45, z: 0.95), refl: 0.45),
  Sphere(center: Vec3(x: -0.8, y:  1.2,  z: -6.2), radius: 0.7,  color: Vec3(x: 0.95, y: 0.85, z: 0.20), refl: 0.30),
  Sphere(center: Vec3(x:  1.1, y: -0.4,  z: -3.2), radius: 0.45, color: Vec3(x: 0.85, y: 0.30, z: 0.90), refl: 0.50),
  Sphere(center: Vec3(x: -1.2, y: -0.55, z: -3.4), radius: 0.35, color: Vec3(x: 0.25, y: 0.90, z: 0.90), refl: 0.40),
]

proc intersectScene(ro, rd: Vec3, outT: var float64, outN, outCol: var Vec3, outRefl: var float64): bool =
  var bestT = 1e30
  var hit = false

  for i in 0 ..< 6:
    let oc = vsub(ro, Spheres[i].center)
    let b = vdot(oc, rd)
    let c = vdot(oc, oc) - Spheres[i].radius * Spheres[i].radius
    let disc = b * b - c
    if disc > 0.0:
      let s = sqrt(disc)
      var t = -b - s
      if t < 1e-4:
        t = -b + s
      if t > 1e-4 and t < bestT:
        bestT = t
        let p = vadd(ro, vmul(rd, t))
        outN = vmul(vsub(p, Spheres[i].center), 1.0 / Spheres[i].radius)
        outCol = Spheres[i].color
        outRefl = Spheres[i].refl
        hit = true

  if rd.y < -1e-6 or rd.y > 1e-6:
    let t = (-1.0 - ro.y) / rd.y
    if t > 1e-4 and t < bestT:
      bestT = t
      let p = vadd(ro, vmul(rd, t))
      let cx = int(floor(p.x * 1.5))
      let cz = int(floor(p.z * 1.5))
      let chk = (cx + cz) and 1
      outN = Vec3(x: 0.0, y: 1.0, z: 0.0)
      outCol = if chk != 0: Vec3(x: 0.85, y: 0.85, z: 0.85) else: Vec3(x: 0.20, y: 0.22, z: 0.26)
      outRefl = 0.20
      hit = true

  outT = bestT
  hit

proc inShadow(p, ldir: Vec3, maxD: float64): bool =
  for i in 0 ..< 6:
    let oc = vsub(p, Spheres[i].center)
    let b = vdot(oc, ldir)
    let c = vdot(oc, oc) - Spheres[i].radius * Spheres[i].radius
    let disc = b * b - c
    if disc > 0.0:
      let s = sqrt(disc)
      let t = -b - s
      if t > 1e-4 and t < maxD:
        return true
  false

proc traceRay(roIn, rdIn: Vec3): Vec3 =
  const lightPos = Vec3(x: 4.0, y: 6.0, z: -1.0)
  var ro = roIn
  var rd = rdIn
  var accum = Vec3(x: 0.0, y: 0.0, z: 0.0)
  var weight = 1.0

  for bounce in 0 ..< 4:
    var t = 0.0
    var refl = 0.0
    var n = Vec3(x: 0.0, y: 0.0, z: 0.0)
    var col = Vec3(x: 0.0, y: 0.0, z: 0.0)
    if not intersectScene(ro, rd, t, n, col, refl):
      let sky = 0.5 * (rd.y + 1.0)
      let bg = Vec3(x: 0.15 + 0.35 * sky, y: 0.25 + 0.45 * sky, z: 0.45 + 0.50 * sky)
      accum = vadd(accum, vmul(bg, weight))
      break

    let p = vadd(ro, vmul(rd, t))
    let toL = vsub(lightPos, p)
    let ldist = sqrt(vdot(toL, toL))
    let ldir = vmul(toL, 1.0 / ldist)

    var diff = 0.0
    var spec = 0.0
    if not inShadow(vadd(p, vmul(n, 1e-4)), ldir, ldist):
      let ndl = vdot(n, ldir)
      if ndl > 0.0:
        diff = ndl
        let hvec = vnorm(vsub(ldir, rd))
        let ndh = vdot(n, hvec)
        if ndh > 0.0:
          let p2 = ndh * ndh
          let p4 = p2 * p2
          let p8 = p4 * p4
          let p16 = p8 * p8
          spec = p16 * p16 * 0.6

    let shade = 0.14 + 0.86 * diff
    let localC = Vec3(
      x: col.x * shade + spec,
      y: col.y * shade + spec,
      z: col.z * shade + spec,
    )
    accum = vadd(accum, vmul(localC, weight * (1.0 - refl)))
    weight *= refl
    if weight < 0.01:
      break

    let rdn = vdot(rd, n)
    rd = vnorm(vsub(rd, vmul(n, 2.0 * rdn)))
    ro = vadd(p, vmul(n, 1e-4))
  accum

type
  WorkerArgs = object
    tid: int
    rowR: ptr UncheckedArray[float64]
    rowG: ptr UncheckedArray[float64]
    rowB: ptr UncheckedArray[float64]

proc worker(w: ptr WorkerArgs) {.thread.} =
  const
    cam = Vec3(x: 0.0, y: 0.35, z: 1.2)
    invAa = 1.0 / float64(Aa * Aa)

  var y = w.tid
  while y < Height:
    var rr = 0.0
    var rg = 0.0
    var rb = 0.0
    for x in 0 ..< Width:
      var pr = 0.0
      var pg = 0.0
      var pb = 0.0
      for sy in 0 ..< Aa:
        let v = 1.0 - 2.0 * (float64(y) + (float64(sy) + 0.5) / float64(Aa)) / float64(Height)
        for sx in 0 ..< Aa:
          let u = 2.0 * (float64(x) + (float64(sx) + 0.5) / float64(Aa)) / float64(Width) - 1.0
          let rd = vnorm(Vec3(x: u, y: v, z: -1.6))
          let c = traceRay(cam, rd)
          pr += (if c.x > 1.0: 1.0 elif c.x < 0.0: 0.0 else: c.x)
          pg += (if c.y > 1.0: 1.0 elif c.y < 0.0: 0.0 else: c.y)
          pb += (if c.z > 1.0: 1.0 elif c.z < 0.0: 0.0 else: c.z)
      rr += pr * invAa
      rg += pg * invAa
      rb += pb * invAa
    w.rowR[y] = rr
    w.rowG[y] = rg
    w.rowB[y] = rb
    y += Threads

proc main() =
  let rr = cast[ptr UncheckedArray[float64]](allocShared(Height * sizeof(float64)))
  let rg = cast[ptr UncheckedArray[float64]](allocShared(Height * sizeof(float64)))
  let rb = cast[ptr UncheckedArray[float64]](allocShared(Height * sizeof(float64)))

  var th: array[Threads, Thread[ptr WorkerArgs]]
  var args: array[Threads, WorkerArgs]
  for t in 0 ..< Threads:
    args[t] = WorkerArgs(tid: t, rowR: rr, rowG: rg, rowB: rb)
    createThread(th[t], worker, addr args[t])
  for t in 0 ..< Threads:
    joinThread(th[t])

  var sumR = 0.0
  var sumG = 0.0
  var sumB = 0.0
  for y in 0 ..< Height:
    sumR += rr[y]
    sumG += rg[y]
    sumB += rb[y]

  deallocShared(rr)
  deallocShared(rg)
  deallocShared(rb)

  let qr = int64(sumR * 100.0 + 0.5)
  let qg = int64(sumG * 100.0 + 0.5)
  let qb = int64(sumB * 100.0 + 0.5)
  echo "RESULT=", qr, ":", qg, ":", qb

main()
