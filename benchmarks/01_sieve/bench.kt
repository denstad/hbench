fun main() {
    val limit = 100_000_000
    val maxK = (limit - 1) ushr 1
    val nbytes = (maxK ushr 3) + 1
    val bits = ByteArray(nbytes)

    var k = 1
    while (true) {
        val p = (k shl 1) + 1
        if (p.toLong() * p.toLong() > limit.toLong()) break
        if (((bits[k ushr 3].toInt() ushr (k and 7)) and 1) == 0) {
            var j = (p * p - 1) ushr 1
            while (j <= maxK) {
                val idx = j ushr 3
                bits[idx] = (bits[idx].toInt() or (1 shl (j and 7))).toByte()
                j += p
            }
        }
        k++
    }

    var count = 1L
    var xsum = 2L
    var i = 1
    while (i <= maxK) {
        if (((bits[i ushr 3].toInt() ushr (i and 7)) and 1) == 0) {
            count++
            xsum = xsum xor ((i shl 1) + 1).toLong()
        }
        i++
    }

    println("RESULT=$count:$xsum")
}
