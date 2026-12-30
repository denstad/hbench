private val K = intArrayOf(
    0x428a2f98, 0x71374491, 0xb5c0fbcfu.toInt(), 0xe9b5dba5u.toInt(),
    0x3956c25b, 0x59f111f1, 0x923f82a4u.toInt(), 0xab1c5ed5u.toInt(),
    0xd807aa98u.toInt(), 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1feu.toInt(), 0x9bdc06a7u.toInt(), 0xc19bf174u.toInt(),
    0xe49b69c1u.toInt(), 0xefbe4786u.toInt(), 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152u.toInt(), 0xa831c66du.toInt(), 0xb00327c8u.toInt(), 0xbf597fc7u.toInt(),
    0xc6e00bf3u.toInt(), 0xd5a79147u.toInt(), 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92eu.toInt(), 0x92722c85u.toInt(),
    0xa2bfe8a1u.toInt(), 0xa81a664bu.toInt(), 0xc24b8b70u.toInt(), 0xc76c51a3u.toInt(),
    0xd192e819u.toInt(), 0xd6990624u.toInt(), 0xf40e3585u.toInt(), 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814u.toInt(), 0x8cc70208u.toInt(),
    0x90befffau.toInt(), 0xa4506cebu.toInt(), 0xbef9a3f7u.toInt(), 0xc67178f2u.toInt()
)

private class Sha256 {
    val h = intArrayOf(
        0x6a09e667, 0xbb67ae85u.toInt(), 0x3c6ef372, 0xa54ff53au.toInt(),
        0x510e527f, 0x9b05688cu.toInt(), 0x1f83d9ab, 0x5be0cd19
    )
    val buf = ByteArray(64)
    val w = IntArray(64)
    var bufLen = 0
    var totalLen = 0L

    private fun compress(blk: ByteArray, off: Int) {
        val w = this.w
        val k = K
        for (i in 0 until 16) {
            val j = off + (i shl 2)
            w[i] = ((blk[j].toInt() and 0xFF) shl 24) or
                ((blk[j + 1].toInt() and 0xFF) shl 16) or
                ((blk[j + 2].toInt() and 0xFF) shl 8) or
                (blk[j + 3].toInt() and 0xFF)
        }
        for (i in 16 until 64) {
            val w15 = w[i - 15]
            val w2 = w[i - 2]
            val s0 = Integer.rotateRight(w15, 7) xor Integer.rotateRight(w15, 18) xor (w15 ushr 3)
            val s1 = Integer.rotateRight(w2, 17) xor Integer.rotateRight(w2, 19) xor (w2 ushr 10)
            w[i] = w[i - 16] + s0 + w[i - 7] + s1
        }

        var a = h[0]
        var b = h[1]
        var c = h[2]
        var d = h[3]
        var e = h[4]
        var f = h[5]
        var g = h[6]
        var hv = h[7]

        for (i in 0 until 64) {
            val s1 = Integer.rotateRight(e, 6) xor Integer.rotateRight(e, 11) xor Integer.rotateRight(e, 25)
            val ch = (e and f) xor (e.inv() and g)
            val t1 = hv + s1 + ch + k[i] + w[i]
            val s0 = Integer.rotateRight(a, 2) xor Integer.rotateRight(a, 13) xor Integer.rotateRight(a, 22)
            val maj = (a and b) xor (a and c) xor (b and c)
            val t2 = s0 + maj
            hv = g
            g = f
            f = e
            e = d + t1
            d = c
            c = b
            b = a
            a = t1 + t2
        }

        h[0] += a
        h[1] += b
        h[2] += c
        h[3] += d
        h[4] += e
        h[5] += f
        h[6] += g
        h[7] += hv
    }

    fun update(data: ByteArray, len: Int) {
        totalLen += len.toLong()
        var off = 0
        if (bufLen > 0) {
            val need = 64 - bufLen
            val take = if (len < need) len else need
            System.arraycopy(data, 0, buf, bufLen, take)
            bufLen += take
            off += take
            if (bufLen == 64) {
                compress(buf, 0)
                bufLen = 0
            }
        }
        while (off + 64 <= len) {
            compress(data, off)
            off += 64
        }
        if (off < len) {
            val rem = len - off
            System.arraycopy(data, off, buf, bufLen, rem)
            bufLen += rem
        }
    }

    fun finish(out: ByteArray) {
        val bits = totalLen * 8L
        buf[bufLen++] = 0x80.toByte()
        if (bufLen > 56) {
            while (bufLen < 64) buf[bufLen++] = 0
            compress(buf, 0)
            bufLen = 0
        }
        while (bufLen < 56) buf[bufLen++] = 0
        for (i in 0 until 8) {
            buf[56 + i] = ((bits ushr (56 - i * 8)) and 0xFFL).toByte()
        }
        compress(buf, 0)
        for (i in 0 until 8) {
            val v = h[i]
            out[i * 4] = (v ushr 24).toByte()
            out[i * 4 + 1] = (v ushr 16).toByte()
            out[i * 4 + 2] = (v ushr 8).toByte()
            out[i * 4 + 3] = v.toByte()
        }
    }
}

fun main() {
    val chunkLen = 1048576
    val chunk = ByteArray(chunkLen)
    for (i in 0 until chunkLen) {
        chunk[i] = (((i * 31 + 17) xor (i ushr 7)) and 0xFF).toByte()
    }

    val st = Sha256()
    for (r in 0 until 128) {
        st.update(chunk, chunkLen)
    }
    val digest = ByteArray(32)
    st.finish(digest)

    val hex = "0123456789abcdef"
    val sb = StringBuilder(71)
    sb.append("RESULT=")
    for (i in 0 until 32) {
        val b = digest[i].toInt() and 0xFF
        sb.append(hex[b ushr 4])
        sb.append(hex[b and 0xF])
    }
    println(sb.toString())
}
