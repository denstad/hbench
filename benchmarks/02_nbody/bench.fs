module Bench

[<Struct>]
type Body =
    val mutable X: float
    val mutable Y: float
    val mutable Z: float
    val mutable Vx: float
    val mutable Vy: float
    val mutable Vz: float
    val Mass: float

    new(x, y, z, vx, vy, vz, mass) =
        { X = x; Y = y; Z = z; Vx = vx; Vy = vy; Vz = vz; Mass = mass }

let advance (bodies: Body[]) (dt: float) =
    let n = bodies.Length
    for i = 0 to n - 1 do
        let mutable bi = bodies.[i]
        for j = i + 1 to n - 1 do
            let mutable bj = bodies.[j]
            let dx = bi.X - bj.X
            let dy = bi.Y - bj.Y
            let dz = bi.Z - bj.Z
            let dist2 = dx * dx + dy * dy + dz * dz
            let dist = sqrt dist2
            let mag = dt / (dist2 * dist)
            let mj = bj.Mass * mag
            let mi = bi.Mass * mag
            bi.Vx <- bi.Vx - dx * mj
            bi.Vy <- bi.Vy - dy * mj
            bi.Vz <- bi.Vz - dz * mj
            bj.Vx <- bj.Vx + dx * mi
            bj.Vy <- bj.Vy + dy * mi
            bj.Vz <- bj.Vz + dz * mi
            bodies.[j] <- bj
        bodies.[i] <- bi

    for i = 0 to n - 1 do
        bodies.[i].X <- bodies.[i].X + bodies.[i].Vx * dt
        bodies.[i].Y <- bodies.[i].Y + bodies.[i].Vy * dt
        bodies.[i].Z <- bodies.[i].Z + bodies.[i].Vz * dt

let energy (bodies: Body[]) =
    let n = bodies.Length
    let mutable e = 0.0
    for i = 0 to n - 1 do
        let bi = bodies.[i]
        e <- e + 0.5 * bi.Mass * (bi.Vx * bi.Vx + bi.Vy * bi.Vy + bi.Vz * bi.Vz)
        for j = i + 1 to n - 1 do
            let bj = bodies.[j]
            let dx = bi.X - bj.X
            let dy = bi.Y - bj.Y
            let dz = bi.Z - bj.Z
            e <- e - (bi.Mass * bj.Mass) / sqrt (dx * dx + dy * dy + dz * dz)
    e

[<EntryPoint>]
let main _ =
    let pi = 3.141592653589793
    let solar = 4.0 * pi * pi
    let days = 365.24

    let bs =
        [|
            Body(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, solar)
            Body(
                4.8414314424647209, -1.16032004402742839, -0.103622044471123109,
                0.00166007664274403694 * days, 0.00769901118419740425 * days, -0.0000690460016972063023 * days,
                0.000954791938424326609 * solar)
            Body(
                8.34336671824457987, 4.12479856412430479, -0.403523417114321381,
                -0.00276742510726862411 * days, 0.00499852801234917238 * days, 0.0000230417297573763929 * days,
                0.000285885980666130812 * solar)
            Body(
                12.894369562139131, -15.1111514016986312, -0.223307578892655734,
                0.00296460137564761618 * days, 0.0023784717395948095 * days, -0.0000296589568540237556 * days,
                0.0000436624404335156298 * solar)
            Body(
                15.3796971148509165, -25.9193146099879641, 0.179258772950371181,
                0.00268067772490389322 * days, 0.00162824170038242295 * days, -0.000095159225451971587 * days,
                0.0000515138902046611451 * solar)
        |]

    let mutable px = 0.0
    let mutable py = 0.0
    let mutable pz = 0.0
    for i = 0 to 4 do
        px <- px + bs.[i].Vx * bs.[i].Mass
        py <- py + bs.[i].Vy * bs.[i].Mass
        pz <- pz + bs.[i].Vz * bs.[i].Mass
    bs.[0].Vx <- -px / solar
    bs.[0].Vy <- -py / solar
    bs.[0].Vz <- -pz / solar

    for _ = 1 to 20000000 do
        advance bs 0.01

    let e = energy bs
    let scaled = int64 (e * 1000000000.0 + (if e < 0.0 then -0.5 else 0.5))
    printfn "RESULT=%d" scaled
    0
