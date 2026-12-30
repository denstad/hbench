module Bench

open System

[<Struct>]
type Vec3 =
    val X: float
    val Y: float
    val Z: float
    new(x, y, z) = { X = x; Y = y; Z = z }

[<Struct>]
type Sphere =
    val Center: Vec3
    val Radius: float
    val Color: Vec3
    val Refl: float
    new(center, radius, color, refl) =
        { Center = center; Radius = radius; Color = color; Refl = refl }

let inline vadd (a: Vec3) (b: Vec3) = Vec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
let inline vsub (a: Vec3) (b: Vec3) = Vec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
let inline vmul (a: Vec3) (s: float) = Vec3(a.X * s, a.Y * s, a.Z * s)
let inline vdot (a: Vec3) (b: Vec3) = a.X * b.X + a.Y * b.Y + a.Z * b.Z
let inline vnorm (a: Vec3) = vmul a (1.0 / sqrt (vdot a a))

let spheres =
    [|
        Sphere(Vec3(0.0, 0.0, -4.5), 1.0, Vec3(0.90, 0.25, 0.20), 0.35)
        Sphere(Vec3(-2.1, -0.2, -5.2), 0.8, Vec3(0.20, 0.85, 0.30), 0.25)
        Sphere(Vec3(2.0, 0.1, -5.0), 0.9, Vec3(0.20, 0.45, 0.95), 0.45)
        Sphere(Vec3(-0.8, 1.2, -6.2), 0.7, Vec3(0.95, 0.85, 0.20), 0.30)
        Sphere(Vec3(1.1, -0.4, -3.2), 0.45, Vec3(0.85, 0.30, 0.90), 0.50)
        Sphere(Vec3(-1.2, -0.55, -3.4), 0.35, Vec3(0.25, 0.90, 0.90), 0.40)
    |]

let intersectScene
    (ro: Vec3)
    (rd: Vec3)
    (outT: byref<float>)
    (outN: byref<Vec3>)
    (outCol: byref<Vec3>)
    (outRefl: byref<float>)
    =
    let mutable bestT = 1e30
    let mutable hit = false
    let sps = spheres

    for i = 0 to sps.Length - 1 do
        let sp = sps.[i]
        let oc = vsub ro sp.Center
        let b = vdot oc rd
        let c = vdot oc oc - sp.Radius * sp.Radius
        let disc = b * b - c
        if disc > 0.0 then
            let s = sqrt disc
            let mutable t = -b - s
            if t < 1e-4 then
                t <- -b + s
            if t > 1e-4 && t < bestT then
                bestT <- t
                let p = vadd ro (vmul rd t)
                outN <- vmul (vsub p sp.Center) (1.0 / sp.Radius)
                outCol <- sp.Color
                outRefl <- sp.Refl
                hit <- true

    if rd.Y < -1e-6 || rd.Y > 1e-6 then
        let t = (-1.0 - ro.Y) / rd.Y
        if t > 1e-4 && t < bestT then
            bestT <- t
            let p = vadd ro (vmul rd t)
            let cx = int (Math.Floor(p.X * 1.5))
            let cz = int (Math.Floor(p.Z * 1.5))
            let chk = (cx + cz) &&& 1
            outN <- Vec3(0.0, 1.0, 0.0)
            outCol <- if chk <> 0 then Vec3(0.85, 0.85, 0.85) else Vec3(0.20, 0.22, 0.26)
            outRefl <- 0.20
            hit <- true

    outT <- bestT
    hit

let inShadow (p: Vec3) (ldir: Vec3) (maxD: float) =
    let sps = spheres
    let mutable shadowed = false
    let mutable i = 0
    while not shadowed && i < sps.Length do
        let sp = sps.[i]
        let oc = vsub p sp.Center
        let b = vdot oc ldir
        let c = vdot oc oc - sp.Radius * sp.Radius
        let disc = b * b - c
        if disc > 0.0 then
            let s = sqrt disc
            let t = -b - s
            if t > 1e-4 && t < maxD then
                shadowed <- true
        i <- i + 1
    shadowed

let traceRay (ro0: Vec3) (rd0: Vec3) =
    let lightPos = Vec3(4.0, 6.0, -1.0)
    let mutable ro = ro0
    let mutable rd = rd0
    let mutable accum = Vec3(0.0, 0.0, 0.0)
    let mutable weight = 1.0
    let mutable bounce = 0
    let mutable t = 0.0
    let mutable n = Vec3(0.0, 0.0, 0.0)
    let mutable col = Vec3(0.0, 0.0, 0.0)
    let mutable refl = 0.0

    while bounce < 4 do
        if not (intersectScene ro rd &t &n &col &refl) then
            let sky = 0.5 * (rd.Y + 1.0)
            let bg = Vec3(0.15 + 0.35 * sky, 0.25 + 0.45 * sky, 0.45 + 0.50 * sky)
            accum <- vadd accum (vmul bg weight)
            bounce <- 4
        else
            let p = vadd ro (vmul rd t)
            let toL = vsub lightPos p
            let ldist = sqrt (vdot toL toL)
            let ldir = vmul toL (1.0 / ldist)

            let mutable diff = 0.0
            let mutable spec = 0.0
            if not (inShadow (vadd p (vmul n 1e-4)) ldir ldist) then
                let ndl = vdot n ldir
                if ndl > 0.0 then
                    diff <- ndl
                    let hvec = vnorm (vsub ldir rd)
                    let ndh = vdot n hvec
                    if ndh > 0.0 then
                        let p2 = ndh * ndh
                        let p4 = p2 * p2
                        let p8 = p4 * p4
                        let p16 = p8 * p8
                        spec <- p16 * p16 * 0.6

            let shade = 0.14 + 0.86 * diff
            let localC = Vec3(col.X * shade + spec, col.Y * shade + spec, col.Z * shade + spec)
            accum <- vadd accum (vmul localC (weight * (1.0 - refl)))
            weight <- weight * refl
            if weight < 0.01 then
                bounce <- 4
            else
                let rdn = vdot rd n
                rd <- vnorm (vsub rd (vmul n (2.0 * rdn)))
                ro <- vadd p (vmul n 1e-4)
                bounce <- bounce + 1
    accum

[<EntryPoint>]
let main _ =
    let W = 512
    let H = 512
    let mutable sumR = 0.0
    let mutable sumG = 0.0
    let mutable sumB = 0.0
    let cam = Vec3(0.0, 0.35, 1.2)

    for y = 0 to H - 1 do
        let v = 1.0 - 2.0 * (float y + 0.5) / float H
        for x = 0 to W - 1 do
            let u = 2.0 * (float x + 0.5) / float W - 1.0
            let rd = vnorm (Vec3(u, v, -1.6))
            let c = traceRay cam rd
            let r = if c.X > 1.0 then 1.0 elif c.X < 0.0 then 0.0 else c.X
            let g = if c.Y > 1.0 then 1.0 elif c.Y < 0.0 then 0.0 else c.Y
            let b = if c.Z > 1.0 then 1.0 elif c.Z < 0.0 then 0.0 else c.Z
            sumR <- sumR + r
            sumG <- sumG + g
            sumB <- sumB + b

    let qr = int64 (sumR * 100.0 + 0.5)
    let qg = int64 (sumG * 100.0 + 0.5)
    let qb = int64 (sumB * 100.0 + 0.5)
    printfn "RESULT=%d:%d:%d" qr qg qb
    0
