struct Vec3 {
    var x: Double
    var y: Double
    var z: Double
}

struct Body {
    var pos: Vec3
    var vel: Vec3
    var mass: Double
}

@inline(__always)
func advance(_ bodies: UnsafeMutablePointer<Body>, _ n: Int, _ dt: Double) {
    var i = 0
    while i < n {
        var bi = bodies[i]
        var j = i &+ 1
        while j < n {
            var bj = bodies[j]
            let dx = bi.pos.x - bj.pos.x
            let dy = bi.pos.y - bj.pos.y
            let dz = bi.pos.z - bj.pos.z
            let dist2 = dx * dx + dy * dy + dz * dz
            let dist = dist2.squareRoot()
            let mag = dt / (dist2 * dist)
            let mj = bj.mass * mag
            let mi = bi.mass * mag
            bi.vel.x -= dx * mj
            bi.vel.y -= dy * mj
            bi.vel.z -= dz * mj
            bj.vel.x += dx * mi
            bj.vel.y += dy * mi
            bj.vel.z += dz * mi
            bodies[j] = bj
            j &+= 1
        }
        bodies[i] = bi
        i &+= 1
    }
    i = 0
    while i < n {
        bodies[i].pos.x += bodies[i].vel.x * dt
        bodies[i].pos.y += bodies[i].vel.y * dt
        bodies[i].pos.z += bodies[i].vel.z * dt
        i &+= 1
    }
}

func energy(_ bodies: UnsafeMutablePointer<Body>, _ n: Int) -> Double {
    var e = 0.0
    for i in 0..<n {
        let bi = bodies[i]
        e += 0.5 * bi.mass * (bi.vel.x * bi.vel.x + bi.vel.y * bi.vel.y + bi.vel.z * bi.vel.z)
        for j in (i + 1)..<n {
            let bj = bodies[j]
            let dx = bi.pos.x - bj.pos.x
            let dy = bi.pos.y - bj.pos.y
            let dz = bi.pos.z - bj.pos.z
            e -= (bi.mass * bj.mass) / (dx * dx + dy * dy + dz * dz).squareRoot()
        }
    }
    return e
}

func runMain() {
    let pi = 3.141592653589793
    let solar = 4.0 * pi * pi
    let days = 365.24

    let bs = UnsafeMutablePointer<Body>.allocate(capacity: 5)
    defer { bs.deallocate() }

    bs[0] = Body(
        pos: Vec3(x: 0.0, y: 0.0, z: 0.0),
        vel: Vec3(x: 0.0, y: 0.0, z: 0.0),
        mass: solar
    )
    bs[1] = Body(
        pos: Vec3(x: 4.8414314424647209, y: -1.16032004402742839, z: -0.103622044471123109),
        vel: Vec3(
            x: 0.00166007664274403694 * days,
            y: 0.00769901118419740425 * days,
            z: -0.0000690460016972063023 * days
        ),
        mass: 0.000954791938424326609 * solar
    )
    bs[2] = Body(
        pos: Vec3(x: 8.34336671824457987, y: 4.12479856412430479, z: -0.403523417114321381),
        vel: Vec3(
            x: -0.00276742510726862411 * days,
            y: 0.00499852801234917238 * days,
            z: 0.0000230417297573763929 * days
        ),
        mass: 0.000285885980666130812 * solar
    )
    bs[3] = Body(
        pos: Vec3(x: 12.894369562139131, y: -15.1111514016986312, z: -0.223307578892655734),
        vel: Vec3(
            x: 0.00296460137564761618 * days,
            y: 0.0023784717395948095 * days,
            z: -0.0000296589568540237556 * days
        ),
        mass: 0.0000436624404335156298 * solar
    )
    bs[4] = Body(
        pos: Vec3(x: 15.3796971148509165, y: -25.9193146099879641, z: 0.179258772950371181),
        vel: Vec3(
            x: 0.00268067772490389322 * days,
            y: 0.00162824170038242295 * days,
            z: -0.000095159225451971587 * days
        ),
        mass: 0.0000515138902046611451 * solar
    )

    var px = 0.0
    var py = 0.0
    var pz = 0.0
    for i in 0..<5 {
        px += bs[i].vel.x * bs[i].mass
        py += bs[i].vel.y * bs[i].mass
        pz += bs[i].vel.z * bs[i].mass
    }
    bs[0].vel.x = -px / solar
    bs[0].vel.y = -py / solar
    bs[0].vel.z = -pz / solar

    var step = 0
    while step < 20_000_000 {
        advance(bs, 5, 0.01)
        step &+= 1
    }

    let e = energy(bs, 5)
    let scaled = Int64(e * 1_000_000_000.0 + (e < 0.0 ? -0.5 : 0.5))
    print("RESULT=\(scaled)")
}

runMain()
