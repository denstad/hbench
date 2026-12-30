private val IV = intArrayOf(
    0x6A09E667, 0xBB67AE85u.toInt(), 0x3C6EF372, 0xA54FF53Au.toInt(),
    0x510E527F, 0x9B05688Cu.toInt(), 0x1F83D9AB, 0x5BE0CD19
)

private val MSG_PERM = intArrayOf(2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8)

private const val FLAG_CHUNK_START = 1
private const val FLAG_CHUNK_END = 2
private const val FLAG_PARENT = 4
private const val FLAG_ROOT = 8

private const val THREADS = 16
private const val CHUNK_BYTES = 4 * 1024 * 1024
private const val NUM_TASKS = 64

private class Blake3Worker {
    val st = IntArray(16)
    val m = IntArray(16)
    val tmp = IntArray(16)
    val cv = IntArray(8)
    val words = IntArray(16)
    val out = IntArray(16)
    val cvStack = IntArray(32 * 8)
    val newCv = IntArray(8)
    val parentWords = IntArray(16)

    private fun g(a: Int, b: Int, c: Int, d: Int, mx: Int, my: Int) {
        val s = st
        s[a] = s[a] + s[b] + mx
        s[d] = Integer.rotateRight(s[d] xor s[a], 16)
        s[c] = s[c] + s[d]
        s[b] = Integer.rotateRight(s[b] xor s[c], 12)
        s[a] = s[a] + s[b] + my
        s[d] = Integer.rotateRight(s[d] xor s[a], 8)
        s[c] = s[c] + s[d]
        s[b] = Integer.rotateRight(s[b] xor s[c], 7)
    }

    private fun compress(cvIn: IntArray, blockWords: IntArray, counter: Long, blockLen: Int, flags: Int) {
        val s = st
        val m = this.m
        val tmp = this.tmp
        val out = this.out
        for (i in 0 until 8) s[i] = cvIn[i]
        s[8] = IV[0]
        s[9] = IV[1]
        s[10] = IV[2]
        s[11] = IV[3]
        s[12] = counter.toInt()
        s[13] = (counter ushr 32).toInt()
        s[14] = blockLen
        s[15] = flags
        for (i in 0 until 16) m[i] = blockWords[i]

        for (r in 0 until 7) {
            g(0, 4, 8, 12, m[0], m[1])
            g(1, 5, 9, 13, m[2], m[3])
            g(2, 6, 10, 14, m[4], m[5])
            g(3, 7, 11, 15, m[6], m[7])
            g(0, 5, 10, 15, m[8], m[9])
            g(1, 6, 11, 12, m[10], m[11])
            g(2, 7, 8, 13, m[12], m[13])
            g(3, 4, 9, 14, m[14], m[15])
            if (r < 6) {
                for (i in 0 until 16) tmp[i] = m[MSG_PERM[i]]
                for (i in 0 until 16) m[i] = tmp[i]
            }
        }

        for (i in 0 until 8) {
            out[i] = s[i] xor s[i + 8]
            out[i + 8] = s[i + 8] xor cvIn[i]
        }
    }

    private fun hashChunk1024(chunk: ByteArray, baseOff: Int, chunkCounter: Long, outCv: IntArray) {
        val cv = this.cv
        val words = this.words
        val out = this.out
        for (i in 0 until 8) cv[i] = IV[i]
        for (b in 0 until 16) {
            val bp = baseOff + b * 64
            for (i in 0 until 16) {
                val p = bp + (i shl 2)
                words[i] = (chunk[p].toInt() and 0xFF) or
                    ((chunk[p + 1].toInt() and 0xFF) shl 8) or
                    ((chunk[p + 2].toInt() and 0xFF) shl 16) or
                    ((chunk[p + 3].toInt() and 0xFF) shl 24)
            }
            var fl = 0
            if (b == 0) fl = fl or FLAG_CHUNK_START
            if (b == 15) fl = fl or FLAG_CHUNK_END
            compress(cv, words, chunkCounter, 64, fl)
            for (i in 0 until 8) cv[i] = out[i]
        }
        for (i in 0 until 8) outCv[i] = cv[i]
    }

    fun runTasks(tid: Int, buf: ByteArray, digests: ByteArray) {
        var taskId = tid
        while (taskId < NUM_TASKS) {
            var stackLen = 0
            var localChunks = 0L
            val baseCounter = taskId.toLong() * 4096L

            var off = 0
            while (off < CHUNK_BYTES) {
                hashChunk1024(buf, off, baseCounter + localChunks, newCv)
                localChunks++
                var totalChunks = localChunks
                while ((totalChunks and 1L) == 0L) {
                    stackLen--
                    val base = stackLen * 8
                    for (i in 0 until 8) parentWords[i] = cvStack[base + i]
                    for (i in 0 until 8) parentWords[8 + i] = newCv[i]
                    var fl = FLAG_PARENT
                    if (totalChunks == 4096L && stackLen == 0) fl = fl or FLAG_ROOT
                    compress(IV, parentWords, 0L, 64, fl)
                    for (i in 0 until 8) newCv[i] = out[i]
                    totalChunks = totalChunks ushr 1
                }
                val dstBase = stackLen * 8
                for (i in 0 until 8) cvStack[dstBase + i] = newCv[i]
                stackLen++
                off += 1024
            }

            val dst = taskId * 32
            for (i in 0 until 8) {
                val word = cvStack[i]
                digests[dst + i * 4 + 0] = (word and 0xFF).toByte()
                digests[dst + i * 4 + 1] = ((word ushr 8) and 0xFF).toByte()
                digests[dst + i * 4 + 2] = ((word ushr 16) and 0xFF).toByte()
                digests[dst + i * 4 + 3] = ((word ushr 24) and 0xFF).toByte()
            }
            taskId += THREADS
        }
    }
}

fun main() {
    val buf = ByteArray(CHUNK_BYTES)
    for (i in 0 until CHUNK_BYTES) {
        buf[i] = (((i * 31 + 17) xor (i ushr 7)) and 0xFF).toByte()
    }

    val digests = ByteArray(NUM_TASKS * 32)
    val threads = Array(THREADS) { tid ->
        Thread {
            Blake3Worker().runTasks(tid, buf, digests)
        }
    }
    for (th in threads) th.start()
    for (th in threads) th.join()

    val xorD = ByteArray(32)
    var fnv = 14695981039346656037uL.toLong()
    val prime = 1099511628211L
    for (t in 0 until NUM_TASKS) {
        val base = t * 32
        for (k in 0 until 32) {
            val b = digests[base + k].toInt() and 0xFF
            xorD[k] = (xorD[k].toInt() xor b).toByte()
            fnv = (fnv xor b.toLong()) * prime
        }
    }

    val hex = "0123456789abcdef"
    val sb = StringBuilder(96)
    sb.append("RESULT=")
    for (k in 0 until 32) {
        val b = xorD[k].toInt() and 0xFF
        sb.append(hex[b ushr 4])
        sb.append(hex[b and 0xF])
    }
    sb.append(':')
    sb.append(java.lang.Long.toUnsignedString(fnv))
    println(sb.toString())
}
