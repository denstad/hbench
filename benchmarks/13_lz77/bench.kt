private const val CORPUS_LEN = 16 * 1024 * 1024
private const val HASH_SIZE = 65536
private const val MAX_DIST = 32767
private const val MAX_MATCH = 131
private val HASH_MUL = 2654435761u.toInt()

private fun loadU32Le(p: ByteArray, off: Int): Int {
    return (p[off].toInt() and 0xFF) or
        ((p[off + 1].toInt() and 0xFF) shl 8) or
        ((p[off + 2].toInt() and 0xFF) shl 16) or
        ((p[off + 3].toInt() and 0xFF) shl 24)
}

private fun hash4(v: Int): Int = (v * HASH_MUL) ushr 16

private fun lz77Compress(src: ByteArray, n: Int, dst: ByteArray): Int {
    val ht = IntArray(HASH_SIZE) { -1 }

    var ip = 0
    var op = 0
    var litStart = 0

    while (ip + 4 <= n) {
        val h = hash4(loadU32Le(src, ip))
        val cand = ht[h]
        ht[h] = ip

        var bestLen = 0
        var bestDist = 0
        if (cand != -1 && ip > cand && (ip - cand) <= MAX_DIST) {
            val dist = ip - cand
            var maxL = n - ip
            if (maxL > MAX_MATCH) maxL = MAX_MATCH
            var mlen = 0
            while (mlen < maxL && src[cand + mlen] == src[ip + mlen]) {
                mlen++
            }
            if (mlen >= 4) {
                bestLen = mlen
                bestDist = dist
            }
        }

        if (bestLen >= 4) {
            while (litStart < ip) {
                var chunk = ip - litStart
                if (chunk > 128) chunk = 128
                dst[op++] = (chunk - 1).toByte()
                System.arraycopy(src, litStart, dst, op, chunk)
                op += chunk
                litStart += chunk
            }
            dst[op++] = (128 + (bestLen - 4)).toByte()
            dst[op++] = (bestDist and 0xFF).toByte()
            dst[op++] = ((bestDist ushr 8) and 0xFF).toByte()

            val nextIp = ip + bestLen
            var cur = ip + 1
            while (cur < nextIp && cur + 4 <= n) {
                ht[hash4(loadU32Le(src, cur))] = cur
                cur++
            }
            ip = nextIp
            litStart = ip
        } else {
            ip++
        }
    }

    while (litStart < n) {
        var chunk = n - litStart
        if (chunk > 128) chunk = 128
        dst[op++] = (chunk - 1).toByte()
        System.arraycopy(src, litStart, dst, op, chunk)
        op += chunk
        litStart += chunk
    }

    return op
}

private fun lz77Decompress(src: ByteArray, compLen: Int, dst: ByteArray): Int {
    var ip = 0
    var op = 0
    while (ip < compLen) {
        val tag = src[ip++].toInt() and 0xFF
        if (tag < 128) {
            val len = tag + 1
            System.arraycopy(src, ip, dst, op, len)
            ip += len
            op += len
        } else {
            val len = (tag - 128) + 4
            val dist = (src[ip].toInt() and 0xFF) or ((src[ip + 1].toInt() and 0xFF) shl 8)
            ip += 2
            val matchPos = op - dist
            for (k in 0 until len) {
                dst[op + k] = dst[matchPos + k]
            }
            op += len
        }
    }
    return op
}

fun main() {
    val src = ByteArray(CORPUS_LEN)
    val comp = ByteArray(CORPUS_LEN + CORPUS_LEN / 32 + 64)
    val dec = ByteArray(CORPUS_LEN)

    val phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n".encodeToByteArray()
    val plen = phrase.size
    var rng = 0x123456789ABCDEF0L
    val add = 0x9E3779B97F4A7C15uL.toLong()
    val mul1 = 0xBF58476D1CE4E5B9uL.toLong()
    val mul2 = 0x94D049BB133111EBuL.toLong()
    var pos = 0
    while (pos < CORPUS_LEN) {
        rng += add
        var z = rng
        z = (z xor (z ushr 30)) * mul1
        z = (z xor (z ushr 27)) * mul2
        z = z xor (z ushr 31)
        if ((z and 3L) != 0L) {
            var take = CORPUS_LEN - pos
            if (take > plen) take = plen
            System.arraycopy(phrase, 0, src, pos, take)
            if (take > 12) src[pos + 11] = ('0'.code + ((z ushr 4) and 7L).toInt()).toByte()
            pos += take
        } else {
            var run = 8 + ((z ushr 8) and 15L).toInt()
            if (run > CORPUS_LEN - pos) run = CORPUS_LEN - pos
            for (k in 0 until run) {
                src[pos + k] = (((z ushr ((k and 7) * 8)) xor (pos + k).toLong()) and 0xFFL).toByte()
            }
            pos += run
        }
    }

    val compLen = lz77Compress(src, CORPUS_LEN, comp)
    val decLen = lz77Decompress(comp, compLen, dec)
    if (decLen != CORPUS_LEN || !src.contentEquals(dec)) {
        error("decompression mismatch")
    }

    var h = 14695981039346656037uL.toLong()
    val prime = 1099511628211L
    for (i in 0 until CORPUS_LEN) {
        h = (h xor (dec[i].toInt() and 0xFF).toLong()) * prime
    }

    println("RESULT=$compLen:${java.lang.Long.toUnsignedString(h)}")
}
