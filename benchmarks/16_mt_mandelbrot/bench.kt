private const val WIDTH = 4096
private const val HEIGHT = 4096
private const val MAX_ITER = 256
private const val THREADS = 16

fun main() {
    val rowBytes = WIDTH ushr 3
    val img = ByteArray(rowBytes * HEIGHT)
    val tInside = LongArray(THREADS)
    val tIters = LongArray(THREADS)
    val tHash = LongArray(THREADS)
    val threads = Array(THREADS) { tid ->
        Thread {
            val invW = 2.0 / WIDTH.toDouble()
            val invH = 2.0 / HEIGHT.toDouble()
            val fnvOffset = 14695981039346656037uL.toLong()
            val fnvPrime = 1099511628211L
            val mixConst = 0x9E3779B97F4A7C15uL.toLong()
            var inside = 0L
            var totalIters = 0L
            var xorHash = 0L

            var y = tid
            while (y < HEIGHT) {
                val ci = y.toDouble() * invH - 1.0
                val rowOff = y * rowBytes
                var byteAcc = 0
                var rh = fnvOffset xor ((y + 1).toLong() * mixConst)
                for (x in 0 until WIDTH) {
                    val cr = x.toDouble() * invW - 1.5
                    var zr = 0.0
                    var zi = 0.0
                    var iter = 0
                    while (iter < MAX_ITER) {
                        val zr2 = zr * zr
                        val zi2 = zi * zi
                        if (zr2 + zi2 > 4.0) break
                        zi = 2.0 * zr * zi + ci
                        zr = zr2 - zi2 + cr
                        iter++
                    }
                    totalIters += iter.toLong()
                    byteAcc = byteAcc shl 1
                    if (iter == MAX_ITER) {
                        byteAcc = byteAcc or 1
                        inside++
                    }
                    if ((x and 7) == 7) {
                        img[rowOff + (x ushr 3)] = byteAcc.toByte()
                        rh = (rh xor (byteAcc and 0xFF).toLong()) * fnvPrime
                        byteAcc = 0
                    }
                }
                xorHash = xorHash xor rh
                y += THREADS
            }

            tInside[tid] = inside
            tIters[tid] = totalIters
            tHash[tid] = xorHash
        }
    }

    for (t in threads) t.start()
    var inside = 0L
    var iters = 0L
    var hash = 0L
    for (i in 0 until THREADS) {
        threads[i].join()
        inside += tInside[i]
        iters += tIters[i]
        hash = hash xor tHash[i]
    }

    println("RESULT=$inside:$iters:${java.lang.Long.toUnsignedString(hash)}")
}
