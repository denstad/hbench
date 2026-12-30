import Glibc

let WIDTH = 1024
let HEIGHT = 1024
let AA = 4
let THREADS = 16

struct Vec3 {
    var x: Double
    var y: Double
    var z: Double
}

struct Sphere {
    var center: Vec3
    var radius: Double
    var color: Vec3
    var refl: Double
}

@inline(__always)
func vadd(_ a: Vec3, _ b: Vec3) -> Vec3 {
    Vec3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z)
}

@inline(__always)
func vsub(_ a: Vec3, _ b: Vec3) -> Vec3 {
    Vec3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z)
}

@inline(__always)
func vmul(_ a: Vec3, _ s: Double) -> Vec3 {
    Vec3(x: a.x * s, y: a.y * s, z: a.z * s)
}

@inline(__always)
func vdot(_ a: Vec3, _ b: Vec3) -> Double {
    a.x * b.x + a.y * b.y + a.z * b.z
}

@inline(__always)
func vnorm(_ a: Vec3) -> Vec3 {
    vmul(a, 1.0 / vdot(a, a).squareRoot())
}

@inline(__always)
func intersectScene(
    _ spheres: UnsafePointer<Sphere>,
    _ ro: Vec3,
    _ rd: Vec3,
    _ outT: inout Double,
    _ outN: inout Vec3,
    _ outCol: inout Vec3,
    _ outRefl: inout Double
) -> Bool {
    var bestT = 1e30
    var hit = false

    var i = 0
    while i < 6 {
        let sp = spheres[i]
        let oc = vsub(ro, sp.center)
        let b = vdot(oc, rd)
        let c = vdot(oc, oc) - sp.radius * sp.radius
        let disc = b * b - c
        if disc > 0.0 {
            let s = disc.squareRoot()
            var t = -b - s
            if t < 1e-4 {
                t = -b + s
            }
            if t > 1e-4 && t < bestT {
                bestT = t
                let p = vadd(ro, vmul(rd, t))
                outN = vmul(vsub(p, sp.center), 1.0 / sp.radius)
                outCol = sp.color
                outRefl = sp.refl
                hit = true
            }
        }
        i &+= 1
    }

    if rd.y < -1e-6 || rd.y > 1e-6 {
        let t = (-1.0 - ro.y) / rd.y
        if t > 1e-4 && t < bestT {
            bestT = t
            let p = vadd(ro, vmul(rd, t))
            let cx = Int(floor(p.x * 1.5))
            let cz = Int(floor(p.z * 1.5))
            let chk = (cx &+ cz) & 1
            outN = Vec3(x: 0.0, y: 1.0, z: 0.0)
            outCol = chk != 0
                ? Vec3(x: 0.85, y: 0.85, z: 0.85)
                : Vec3(x: 0.20, y: 0.22, z: 0.26)
            outRefl = 0.20
            hit = true
        }
    }

    outT = bestT
    return hit
}

@inline(__always)
func inShadow(_ spheres: UnsafePointer<Sphere>, _ p: Vec3, _ ldir: Vec3, _ maxD: Double) -> Bool {
    var i = 0
    while i < 6 {
        let sp = spheres[i]
        let oc = vsub(p, sp.center)
        let b = vdot(oc, ldir)
        let c = vdot(oc, oc) - sp.radius * sp.radius
        let disc = b * b - c
        if disc > 0.0 {
            let s = disc.squareRoot()
            let t = -b - s
            if t > 1e-4 && t < maxD {
                return true
            }
        }
        i &+= 1
    }
    return false
}

@inline(__always)
func traceRay(_ spheres: UnsafePointer<Sphere>, _ ro0: Vec3, _ rd0: Vec3) -> Vec3 {
    let lightPos = Vec3(x: 4.0, y: 6.0, z: -1.0)
    var ro = ro0
    var rd = rd0
    var accum = Vec3(x: 0.0, y: 0.0, z: 0.0)
    var weight = 1.0

    var bounce = 0
    while bounce < 4 {
        var t = 0.0
        var refl = 0.0
        var n = Vec3(x: 0.0, y: 0.0, z: 0.0)
        var col = Vec3(x: 0.0, y: 0.0, z: 0.0)
        if !intersectScene(spheres, ro, rd, &t, &n, &col, &refl) {
            let sky = 0.5 * (rd.y + 1.0)
            let bg = Vec3(x: 0.15 + 0.35 * sky, y: 0.25 + 0.45 * sky, z: 0.45 + 0.50 * sky)
            accum = vadd(accum, vmul(bg, weight))
            break
        }

        let p = vadd(ro, vmul(rd, t))
        let toL = vsub(lightPos, p)
        let ldist = vdot(toL, toL).squareRoot()
        let ldir = vmul(toL, 1.0 / ldist)

        var diff = 0.0
        var spec = 0.0
        if !inShadow(spheres, vadd(p, vmul(n, 1e-4)), ldir, ldist) {
            let ndl = vdot(n, ldir)
            if ndl > 0.0 {
                diff = ndl
                let hvec = vnorm(vsub(ldir, rd))
                let ndh = vdot(n, hvec)
                if ndh > 0.0 {
                    let p2 = ndh * ndh
                    let p4 = p2 * p2
                    let p8 = p4 * p4
                    let p16 = p8 * p8
                    spec = p16 * p16 * 0.6
                }
            }
        }

        let shade = 0.14 + 0.86 * diff
        let localC = Vec3(
            x: col.x * shade + spec,
            y: col.y * shade + spec,
            z: col.z * shade + spec
        )
        accum = vadd(accum, vmul(localC, weight * (1.0 - refl)))
        weight *= refl
        if weight < 0.01 {
            break
        }

        let rdn = vdot(rd, n)
        rd = vnorm(vsub(rd, vmul(n, 2.0 * rdn)))
        ro = vadd(p, vmul(n, 1e-4))
        bounce &+= 1
    }
    return accum
}

struct WorkerArgs {
    var tid: Int
    var spheres: UnsafePointer<Sphere>
    var rowR: UnsafeMutablePointer<Double>
    var rowG: UnsafeMutablePointer<Double>
    var rowB: UnsafeMutablePointer<Double>
}

func workerMain(_ raw: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
    let w = raw!.assumingMemoryBound(to: WorkerArgs.self)
    let tid = w.pointee.tid
    let spheres = w.pointee.spheres
    let rowR = w.pointee.rowR
    let rowG = w.pointee.rowG
    let rowB = w.pointee.rowB
    let cam = Vec3(x: 0.0, y: 0.35, z: 1.2)
    let invAA = 1.0 / Double(AA * AA)

    var y = tid
    while y < HEIGHT {
        var rr = 0.0
        var rg = 0.0
        var rb = 0.0
        var x = 0
        while x < WIDTH {
            var pr = 0.0
            var pg = 0.0
            var pb = 0.0
            var sy = 0
            while sy < AA {
                let v = 1.0 - 2.0 * (Double(y) + (Double(sy) + 0.5) / Double(AA)) / Double(HEIGHT)
                var sx = 0
                while sx < AA {
                    let u = 2.0 * (Double(x) + (Double(sx) + 0.5) / Double(AA)) / Double(WIDTH) - 1.0
                    let rd = vnorm(Vec3(x: u, y: v, z: -1.6))
                    let c = traceRay(spheres, cam, rd)
                    pr += c.x > 1.0 ? 1.0 : (c.x < 0.0 ? 0.0 : c.x)
                    pg += c.y > 1.0 ? 1.0 : (c.y < 0.0 ? 0.0 : c.y)
                    pb += c.z > 1.0 ? 1.0 : (c.z < 0.0 ? 0.0 : c.z)
                    sx &+= 1
                }
                sy &+= 1
            }
            rr += pr * invAA
            rg += pg * invAA
            rb += pb * invAA
            x &+= 1
        }
        rowR[y] = rr
        rowG[y] = rg
        rowB[y] = rb
        y &+= THREADS
    }
    return nil
}

func runMain() {
    let spheres = UnsafeMutablePointer<Sphere>.allocate(capacity: 6)
    let rr = UnsafeMutablePointer<Double>.allocate(capacity: HEIGHT)
    let rg = UnsafeMutablePointer<Double>.allocate(capacity: HEIGHT)
    let rb = UnsafeMutablePointer<Double>.allocate(capacity: HEIGHT)
    defer {
        spheres.deallocate()
        rr.deallocate()
        rg.deallocate()
        rb.deallocate()
    }

    spheres[0] = Sphere(center: Vec3(x: 0.0, y: 0.0, z: -4.5), radius: 1.0, color: Vec3(x: 0.90, y: 0.25, z: 0.20), refl: 0.35)
    spheres[1] = Sphere(center: Vec3(x: -2.1, y: -0.2, z: -5.2), radius: 0.8, color: Vec3(x: 0.20, y: 0.85, z: 0.30), refl: 0.25)
    spheres[2] = Sphere(center: Vec3(x: 2.0, y: 0.1, z: -5.0), radius: 0.9, color: Vec3(x: 0.20, y: 0.45, z: 0.95), refl: 0.45)
    spheres[3] = Sphere(center: Vec3(x: -0.8, y: 1.2, z: -6.2), radius: 0.7, color: Vec3(x: 0.95, y: 0.85, z: 0.20), refl: 0.30)
    spheres[4] = Sphere(center: Vec3(x: 1.1, y: -0.4, z: -3.2), radius: 0.45, color: Vec3(x: 0.85, y: 0.30, z: 0.90), refl: 0.50)
    spheres[5] = Sphere(center: Vec3(x: -1.2, y: -0.55, z: -3.4), radius: 0.35, color: Vec3(x: 0.25, y: 0.90, z: 0.90), refl: 0.40)

    let args = UnsafeMutablePointer<WorkerArgs>.allocate(capacity: THREADS)
    defer { args.deallocate() }
    var threads = [pthread_t](repeating: 0, count: THREADS)

    for t in 0..<THREADS {
        args[t] = WorkerArgs(tid: t, spheres: spheres, rowR: rr, rowG: rg, rowB: rb)
        var tid: pthread_t = 0
        if pthread_create(&tid, nil, workerMain, args.advanced(by: t)) != 0 {
            abort()
        }
        threads[t] = tid
    }
    for t in 0..<THREADS {
        pthread_join(threads[t], nil)
    }

    var sumR = 0.0
    var sumG = 0.0
    var sumB = 0.0
    for y in 0..<HEIGHT {
        sumR += rr[y]
        sumG += rg[y]
        sumB += rb[y]
    }

    let qr = Int64(sumR * 100.0 + 0.5)
    let qg = Int64(sumG * 100.0 + 0.5)
    let qb = Int64(sumB * 100.0 + 0.5)
    print("RESULT=\(qr):\(qg):\(qb)")
}

runMain()
