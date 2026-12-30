fun main() {
    val w = 2048
    val h = 2048
    val maxIter = 256
    val rowBytes = w ushr 3
    val total = rowBytes * h
    val img = ByteArray(total)

    var inside = 0L
    val invW = 2.0 / w.toDouble()
    val invH = 2.0 / h.toDouble()

    for (y in 0 until h) {
        val ci = y.toDouble() * invH - 1.0
        val rowOff = y * rowBytes
        var byteAcc = 0
        for (x in 0 until w) {
            val cr = x.toDouble() * invW - 1.5
            var zr = 0.0
            var zi = 0.0
            var iter = 0
            while (iter < maxIter) {
                val zr2 = zr * zr
                val zi2 = zi * zi
                if (zr2 + zi2 > 4.0) break
                zi = 2.0 * zr * zi + ci
                zr = zr2 - zi2 + cr
                iter++
            }
            byteAcc = byteAcc shl 1
            if (iter == maxIter) {
                byteAcc = byteAcc or 1
                inside++
            }
            if ((x and 7) == 7) {
                img[rowOff + (x ushr 3)] = byteAcc.toByte()
                byteAcc = 0
            }
        }
    }

    var hash = 14695981039346656037uL.toLong()
    val prime = 1099511628211L
    for (i in 0 until total) {
        hash = (hash xor (img[i].toInt() and 0xFF).toLong()) * prime
    }

    println("RESULT=$inside:${java.lang.Long.toUnsignedString(hash)}")
}
