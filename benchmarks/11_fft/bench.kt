import kotlin.math.cos
import kotlin.math.sin

private const val FFT_N = 262144
private const val FFT_PASSES = 12
private const val PI = 3.14159265358979323846

private fun fftInplace(re: DoubleArray, im: DoubleArray, n: Int) {
    var j = 0
    for (i in 1 until n) {
        var bit = n ushr 1
        while ((j and bit) != 0) {
            j = j xor bit
            bit = bit ushr 1
        }
        j = j xor bit
        if (i < j) {
            val tr = re[i]
            re[i] = re[j]
            re[j] = tr
            val ti = im[i]
            im[i] = im[j]
            im[j] = ti
        }
    }

    var len = 2
    while (len <= n) {
        val half = len ushr 1
        val ang = -2.0 * PI / len.toDouble()
        val wlenR = cos(ang)
        val wlenI = sin(ang)
        var i = 0
        while (i < n) {
            var wr = 1.0
            var wi = 0.0
            for (k in 0 until half) {
                val u = i + k
                val v = u + half
                val vr = re[v] * wr - im[v] * wi
                val vi = re[v] * wi + im[v] * wr
                val ur = re[u]
                val ui = im[u]
                re[u] = ur + vr
                im[u] = ui + vi
                re[v] = ur - vr
                im[v] = ui - vi
                val nwr = wr * wlenR - wi * wlenI
                val nwi = wr * wlenI + wi * wlenR
                wr = nwr
                wi = nwi
            }
            i += len
        }
        len = len shl 1
    }
}

fun main() {
    val re = DoubleArray(FFT_N)
    val im = DoubleArray(FFT_N)

    var sumR = 0.0
    var sumI = 0.0
    for (p in 0 until FFT_PASSES) {
        for (i in 0 until FFT_N) {
            val v1 = (i * 73 + p * 31 + 19) and 1023
            val v2 = (i * 19 + p * 97 + 7) and 1023
            re[i] = (v1.toDouble() - 512.0) / 512.0
            im[i] = (v2.toDouble() - 512.0) / 1024.0
        }
        fftInplace(re, im, FFT_N)
        var i = 0
        while (i < FFT_N) {
            sumR += re[i]
            sumI += im[i]
            i += 17
        }
    }

    val qr = (sumR * 100.0 + if (sumR < 0.0) -0.5 else 0.5).toLong()
    val qi = (sumI * 100.0 + if (sumI < 0.0) -0.5 else 0.5).toLong()
    println("RESULT=$qr:$qi")
}
