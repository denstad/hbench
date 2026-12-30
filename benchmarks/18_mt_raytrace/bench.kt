import kotlin.math.floor
import kotlin.math.sqrt

private const val WIDTH = 1024
private const val HEIGHT = 1024
private const val AA = 4
private const val THREADS = 16

private val SCX = doubleArrayOf(0.0, -2.1, 2.0, -0.8, 1.1, -1.2)
private val SCY = doubleArrayOf(0.0, -0.2, 0.1, 1.2, -0.4, -0.55)
private val SCZ = doubleArrayOf(-4.5, -5.2, -5.0, -6.2, -3.2, -3.4)
private val SRAD = doubleArrayOf(1.0, 0.8, 0.9, 0.7, 0.45, 0.35)
private val SCOLX = doubleArrayOf(0.90, 0.20, 0.20, 0.95, 0.85, 0.25)
private val SCOLY = doubleArrayOf(0.25, 0.85, 0.45, 0.85, 0.30, 0.90)
private val SCOLZ = doubleArrayOf(0.20, 0.30, 0.95, 0.20, 0.90, 0.90)
private val SREFL = doubleArrayOf(0.35, 0.25, 0.45, 0.30, 0.50, 0.40)

private class Tracer {
    var hitT = 0.0
    var hitNx = 0.0
    var hitNy = 0.0
    var hitNz = 0.0
    var hitColX = 0.0
    var hitColY = 0.0
    var hitColZ = 0.0
    var hitRefl = 0.0

    var resX = 0.0
    var resY = 0.0
    var resZ = 0.0

    private fun intersectScene(rox: Double, roy: Double, roz: Double, rdx: Double, rdy: Double, rdz: Double): Boolean {
        var bestT = 1e30
        var hit = false

        for (i in 0 until 6) {
            val ocx = rox - SCX[i]
            val ocy = roy - SCY[i]
            val ocz = roz - SCZ[i]
            val b = ocx * rdx + ocy * rdy + ocz * rdz
            val rad = SRAD[i]
            val c = ocx * ocx + ocy * ocy + ocz * ocz - rad * rad
            val disc = b * b - c
            if (disc > 0.0) {
                val s = sqrt(disc)
                var t = -b - s
                if (t < 1e-4) t = -b + s
                if (t > 1e-4 && t < bestT) {
                    bestT = t
                    val px = rox + rdx * t
                    val py = roy + rdy * t
                    val pz = roz + rdz * t
                    val invR = 1.0 / rad
                    hitNx = (px - SCX[i]) * invR
                    hitNy = (py - SCY[i]) * invR
                    hitNz = (pz - SCZ[i]) * invR
                    hitColX = SCOLX[i]
                    hitColY = SCOLY[i]
                    hitColZ = SCOLZ[i]
                    hitRefl = SREFL[i]
                    hit = true
                }
            }
        }

        if (rdy < -1e-6 || rdy > 1e-6) {
            val t = (-1.0 - roy) / rdy
            if (t > 1e-4 && t < bestT) {
                bestT = t
                val px = rox + rdx * t
                val pz = roz + rdz * t
                val cx = floor(px * 1.5).toInt()
                val cz = floor(pz * 1.5).toInt()
                val chk = (cx + cz) and 1
                hitNx = 0.0
                hitNy = 1.0
                hitNz = 0.0
                if (chk != 0) {
                    hitColX = 0.85
                    hitColY = 0.85
                    hitColZ = 0.85
                } else {
                    hitColX = 0.20
                    hitColY = 0.22
                    hitColZ = 0.26
                }
                hitRefl = 0.20
                hit = true
            }
        }

        hitT = bestT
        return hit
    }

    private fun inShadow(px: Double, py: Double, pz: Double, ldx: Double, ldy: Double, ldz: Double, maxD: Double): Boolean {
        for (i in 0 until 6) {
            val ocx = px - SCX[i]
            val ocy = py - SCY[i]
            val ocz = pz - SCZ[i]
            val b = ocx * ldx + ocy * ldy + ocz * ldz
            val rad = SRAD[i]
            val c = ocx * ocx + ocy * ocy + ocz * ocz - rad * rad
            val disc = b * b - c
            if (disc > 0.0) {
                val s = sqrt(disc)
                val t = -b - s
                if (t > 1e-4 && t < maxD) return true
            }
        }
        return false
    }

    fun traceRay(roX0: Double, roY0: Double, roZ0: Double, rdX0: Double, rdY0: Double, rdZ0: Double) {
        var rox = roX0
        var roy = roY0
        var roz = roZ0
        var rdx = rdX0
        var rdy = rdY0
        var rdz = rdZ0
        var accX = 0.0
        var accY = 0.0
        var accZ = 0.0
        var weight = 1.0

        for (bounce in 0 until 4) {
            if (!intersectScene(rox, roy, roz, rdx, rdy, rdz)) {
                val sky = 0.5 * (rdy + 1.0)
                accX += (0.15 + 0.35 * sky) * weight
                accY += (0.25 + 0.45 * sky) * weight
                accZ += (0.45 + 0.50 * sky) * weight
                break
            }

            val t = hitT
            val nx = hitNx
            val ny = hitNy
            val nz = hitNz
            val colX = hitColX
            val colY = hitColY
            val colZ = hitColZ
            val refl = hitRefl

            val px = rox + rdx * t
            val py = roy + rdy * t
            val pz = roz + rdz * t
            val toLx = 4.0 - px
            val toLy = 6.0 - py
            val toLz = -1.0 - pz
            val ldist = sqrt(toLx * toLx + toLy * toLy + toLz * toLz)
            val invLd = 1.0 / ldist
            val ldx = toLx * invLd
            val ldy = toLy * invLd
            val ldz = toLz * invLd

            var diff = 0.0
            var spec = 0.0
            if (!inShadow(px + nx * 1e-4, py + ny * 1e-4, pz + nz * 1e-4, ldx, ldy, ldz, ldist)) {
                val ndl = nx * ldx + ny * ldy + nz * ldz
                if (ndl > 0.0) {
                    diff = ndl
                    val hx = ldx - rdx
                    val hy = ldy - rdy
                    val hz = ldz - rdz
                    val hinv = 1.0 / sqrt(hx * hx + hy * hy + hz * hz)
                    val ndh = nx * (hx * hinv) + ny * (hy * hinv) + nz * (hz * hinv)
                    if (ndh > 0.0) {
                        val p2 = ndh * ndh
                        val p4 = p2 * p2
                        val p8 = p4 * p4
                        val p16 = p8 * p8
                        spec = p16 * p16 * 0.6
                    }
                }
            }

            val shade = 0.14 + 0.86 * diff
            val wLocal = weight * (1.0 - refl)
            accX += (colX * shade + spec) * wLocal
            accY += (colY * shade + spec) * wLocal
            accZ += (colZ * shade + spec) * wLocal
            weight *= refl
            if (weight < 0.01) break

            val rdn = rdx * nx + rdy * ny + rdz * nz
            val nrdx = rdx - nx * (2.0 * rdn)
            val nrdy = rdy - ny * (2.0 * rdn)
            val nrdz = rdz - nz * (2.0 * rdn)
            val invR = 1.0 / sqrt(nrdx * nrdx + nrdy * nrdy + nrdz * nrdz)
            rdx = nrdx * invR
            rdy = nrdy * invR
            rdz = nrdz * invR
            rox = px + nx * 1e-4
            roy = py + ny * 1e-4
            roz = pz + nz * 1e-4
        }

        resX = accX
        resY = accY
        resZ = accZ
    }
}

fun main() {
    val rowR = DoubleArray(HEIGHT)
    val rowG = DoubleArray(HEIGHT)
    val rowB = DoubleArray(HEIGHT)

    val threads = Array(THREADS) { tid ->
        Thread {
            val tracer = Tracer()
            val invAa = 1.0 / (AA * AA).toDouble()
            val aaD = AA.toDouble()
            val wD = WIDTH.toDouble()
            val hD = HEIGHT.toDouble()

            var y = tid
            while (y < HEIGHT) {
                var rr = 0.0
                var rg = 0.0
                var rb = 0.0
                for (x in 0 until WIDTH) {
                    var pr = 0.0
                    var pg = 0.0
                    var pb = 0.0
                    for (sy in 0 until AA) {
                        val v = 1.0 - 2.0 * (y.toDouble() + (sy.toDouble() + 0.5) / aaD) / hD
                        for (sx in 0 until AA) {
                            val u = 2.0 * (x.toDouble() + (sx.toDouble() + 0.5) / aaD) / wD - 1.0
                            val inv = 1.0 / sqrt(u * u + v * v + (-1.6) * (-1.6))
                            tracer.traceRay(0.0, 0.35, 1.2, u * inv, v * inv, -1.6 * inv)
                            val cx = tracer.resX
                            val cy = tracer.resY
                            val cz = tracer.resZ
                            pr += if (cx > 1.0) 1.0 else if (cx < 0.0) 0.0 else cx
                            pg += if (cy > 1.0) 1.0 else if (cy < 0.0) 0.0 else cy
                            pb += if (cz > 1.0) 1.0 else if (cz < 0.0) 0.0 else cz
                        }
                    }
                    rr += pr * invAa
                    rg += pg * invAa
                    rb += pb * invAa
                }
                rowR[y] = rr
                rowG[y] = rg
                rowB[y] = rb
                y += THREADS
            }
        }
    }

    for (th in threads) th.start()
    for (th in threads) th.join()

    var sumR = 0.0
    var sumG = 0.0
    var sumB = 0.0
    for (y in 0 until HEIGHT) {
        sumR += rowR[y]
        sumG += rowG[y]
        sumB += rowB[y]
    }

    val qr = (sumR * 100.0 + 0.5).toLong()
    val qg = (sumG * 100.0 + 0.5).toLong()
    val qb = (sumB * 100.0 + 0.5).toLong()
    println("RESULT=$qr:$qg:$qb")
}
