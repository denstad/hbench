import kotlin.math.sqrt

private fun advance(
    px: DoubleArray, py: DoubleArray, pz: DoubleArray,
    vx: DoubleArray, vy: DoubleArray, vz: DoubleArray,
    mass: DoubleArray, n: Int, dt: Double
) {
    for (i in 0 until n) {
        val bix = px[i]
        val biy = py[i]
        val biz = pz[i]
        var bvx = vx[i]
        var bvy = vy[i]
        var bvz = vz[i]
        val bim = mass[i]
        for (j in i + 1 until n) {
            val dx = bix - px[j]
            val dy = biy - py[j]
            val dz = biz - pz[j]
            val dist2 = dx * dx + dy * dy + dz * dz
            val dist = sqrt(dist2)
            val mag = dt / (dist2 * dist)
            val mj = mass[j] * mag
            val mi = bim * mag
            bvx -= dx * mj
            bvy -= dy * mj
            bvz -= dz * mj
            vx[j] += dx * mi
            vy[j] += dy * mi
            vz[j] += dz * mi
        }
        vx[i] = bvx
        vy[i] = bvy
        vz[i] = bvz
    }
    for (i in 0 until n) {
        px[i] += vx[i] * dt
        py[i] += vy[i] * dt
        pz[i] += vz[i] * dt
    }
}

private fun energy(
    px: DoubleArray, py: DoubleArray, pz: DoubleArray,
    vx: DoubleArray, vy: DoubleArray, vz: DoubleArray,
    mass: DoubleArray, n: Int
): Double {
    var e = 0.0
    for (i in 0 until n) {
        val bvx = vx[i]
        val bvy = vy[i]
        val bvz = vz[i]
        val bim = mass[i]
        e += 0.5 * bim * (bvx * bvx + bvy * bvy + bvz * bvz)
        val bix = px[i]
        val biy = py[i]
        val biz = pz[i]
        for (j in i + 1 until n) {
            val dx = bix - px[j]
            val dy = biy - py[j]
            val dz = biz - pz[j]
            e -= (bim * mass[j]) / sqrt(dx * dx + dy * dy + dz * dz)
        }
    }
    return e
}

fun main() {
    val pi = 3.141592653589793
    val solar = 4.0 * pi * pi
    val days = 365.24

    val px = doubleArrayOf(
        0.0,
        4.8414314424647209,
        8.34336671824457987,
        12.894369562139131,
        15.3796971148509165
    )
    val py = doubleArrayOf(
        0.0,
        -1.16032004402742839,
        4.12479856412430479,
        -15.1111514016986312,
        -25.9193146099879641
    )
    val pz = doubleArrayOf(
        0.0,
        -0.103622044471123109,
        -0.403523417114321381,
        -0.223307578892655734,
        0.179258772950371181
    )
    val vx = doubleArrayOf(
        0.0,
        0.00166007664274403694 * days,
        -0.00276742510726862411 * days,
        0.00296460137564761618 * days,
        0.00268067772490389322 * days
    )
    val vy = doubleArrayOf(
        0.0,
        0.00769901118419740425 * days,
        0.00499852801234917238 * days,
        0.0023784717395948095 * days,
        0.00162824170038242295 * days
    )
    val vz = doubleArrayOf(
        0.0,
        -0.0000690460016972063023 * days,
        0.0000230417297573763929 * days,
        -0.0000296589568540237556 * days,
        -0.000095159225451971587 * days
    )
    val mass = doubleArrayOf(
        solar,
        0.000954791938424326609 * solar,
        0.000285885980666130812 * solar,
        0.0000436624404335156298 * solar,
        0.0000515138902046611451 * solar
    )

    var mx = 0.0
    var my = 0.0
    var mz = 0.0
    for (i in 0 until 5) {
        mx += vx[i] * mass[i]
        my += vy[i] * mass[i]
        mz += vz[i] * mass[i]
    }
    vx[0] = -mx / solar
    vy[0] = -my / solar
    vz[0] = -mz / solar

    var step = 0L
    while (step < 20_000_000L) {
        advance(px, py, pz, vx, vy, vz, mass, 5, 0.01)
        step++
    }

    val e = energy(px, py, pz, vx, vy, vz, mass, 5)
    val scaled = (e * 1000000000.0 + if (e < 0.0) -0.5 else 0.5).toLong()
    println("RESULT=$scaled")
}
