fun main() {
    val n = 512
    val nn = n * n
    val a = DoubleArray(nn)
    val b = DoubleArray(nn)
    val c = DoubleArray(nn)

    for (i in 0 until n) {
        val row = i * n
        for (j in 0 until n) {
            a[row + j] = (((i * 131 + j * 17) % 1024).toDouble() - 512.0) / 512.0
            b[row + j] = (((i * 37 + j * 97) % 1024).toDouble() - 512.0) / 512.0
        }
    }

    for (i in 0 until n) {
        val ci = i * n
        for (k in 0 until n) {
            val aik = a[ci + k]
            val bk = k * n
            for (j in 0 until n) {
                c[ci + j] += aik * b[bk + j]
            }
        }
    }

    var trace = 0.0
    for (i in 0 until n) {
        trace += c[i * n + i]
    }
    var sample = 0.0
    var idx = 0
    while (idx < nn) {
        sample += c[idx]
        idx += 7
    }

    val tr = (trace * 1000000.0 + if (trace < 0.0) -0.5 else 0.5).toLong()
    val sp = (sample * 1000000.0 + if (sample < 0.0) -0.5 else 0.5).toLong()
    println("RESULT=$tr:$sp")
}
