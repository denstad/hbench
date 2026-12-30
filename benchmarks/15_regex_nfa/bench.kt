private const val OP_CHAR = 0
private const val OP_RANGE = 1
private const val OP_ANY = 2
private const val OP_SPLIT = 3
private const val OP_JMP = 4
private const val OP_MATCH = 5

private const val NUM_STATES = 29
private const val NUM_LINES = 400_000
private const val LINE_LEN = 64

private val PROG_OP = intArrayOf(
    OP_SPLIT, OP_ANY, OP_JMP,
    OP_SPLIT, OP_CHAR, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR, OP_CHAR, OP_CHAR,
    OP_RANGE, OP_SPLIT,
    OP_CHAR,
    OP_RANGE, OP_SPLIT,
    OP_SPLIT, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR,
    OP_SPLIT, OP_RANGE, OP_JMP, OP_RANGE, OP_SPLIT,
    OP_MATCH
)

private val PROG_C1 = intArrayOf(
    0, 0, 0,
    0, 'e'.code, 'r'.code, 'r'.code, 0, 'w'.code, 'a'.code, 'r'.code, 'n'.code,
    '0'.code, 0,
    ':'.code,
    'a'.code, 0,
    0, 'd'.code, 'x'.code, 0, 'v'.code, 'k'.code,
    0, '0'.code, 0, 'a'.code, 0,
    0
)

private val PROG_C2 = intArrayOf(
    0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0,
    '9'.code, 0,
    0,
    'z'.code, 0,
    0, 0, 0, 0, 0, 0,
    0, '9'.code, 0, 'f'.code, 0,
    0
)

private val PROG_X = intArrayOf(
    3, 0, 0,
    4, 0, 0, 0, 12, 0, 0, 0, 0,
    0, 12,
    0,
    0, 15,
    18, 0, 0, 23, 0, 0,
    24, 0, 27, 0, 23,
    0
)

private val PROG_Y = intArrayOf(
    1, 0, 0,
    8, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 14,
    0,
    0, 17,
    21, 0, 0, 0, 0, 0,
    26, 0, 0, 0, 28,
    0
)

private class NfaMatcher {
    val visited = IntArray(NUM_STATES)
    val stack = IntArray(64)
    val cur = IntArray(NUM_STATES)
    val nxt = IntArray(NUM_STATES)
    var gen = 0

    private fun addState(list: IntArray, len0: Int, g: Int, pc: Int): Int {
        var len = len0
        val stk = stack
        val vis = visited
        var sp = 0
        stk[sp++] = pc
        while (sp > 0) {
            val s = stk[--sp]
            if (vis[s] == g) continue
            vis[s] = g
            val op = PROG_OP[s]
            if (op == OP_SPLIT) {
                stk[sp++] = PROG_Y[s]
                stk[sp++] = PROG_X[s]
            } else if (op == OP_JMP) {
                stk[sp++] = PROG_X[s]
            } else {
                list[len++] = s
            }
        }
        return len
    }

    fun match(line: ByteArray, len: Int): Boolean {
        var curList = cur
        var nxtList = nxt
        var g = ++gen
        var curLen = addState(curList, 0, g, 0)

        for (i in 0 until len) {
            val ch = line[i].toInt() and 0xFF
            var nxtLen = 0
            g = ++gen
            for (k in 0 until curLen) {
                val s = curList[k]
                when (PROG_OP[s]) {
                    OP_MATCH -> return true
                    OP_CHAR -> if (ch == PROG_C1[s]) nxtLen = addState(nxtList, nxtLen, g, s + 1)
                    OP_RANGE -> if (ch >= PROG_C1[s] && ch <= PROG_C2[s]) nxtLen = addState(nxtList, nxtLen, g, s + 1)
                    OP_ANY -> nxtLen = addState(nxtList, nxtLen, g, s + 1)
                }
            }
            curLen = nxtLen
            if (curLen == 0) return false
            val tmp = curList
            curList = nxtList
            nxtList = tmp
        }

        for (k in 0 until curLen) {
            if (PROG_OP[curList[k]] == OP_MATCH) return true
        }
        return false
    }
}

fun main() {
    val line = ByteArray(LINE_LEN)
    val matcher = NfaMatcher()
    var rng = 0xCAFEBABE12345678uL.toLong()
    val add = 0x9E3779B97F4A7C15uL.toLong()
    val mul1 = 0xBF58476D1CE4E5B9uL.toLong()
    val mul2 = 0x94D049BB133111EBuL.toLong()
    val fnvPrime = 1099511628211L

    fun splitmix64(): Long {
        rng += add
        var z = rng
        z = (z xor (z ushr 30)) * mul1
        z = (z xor (z ushr 27)) * mul2
        return z xor (z ushr 31)
    }

    var matches = 0L
    var checksum = 14695981039346656037uL.toLong()
    val hex = "0123456789abcdef".encodeToByteArray()

    for (idx in 0 until NUM_LINES) {
        val r0 = splitmix64()
        val r1 = splitmix64()
        for (i in 0 until LINE_LEN) {
            val v = r0 + i.toLong() * 7L + idx.toLong()
            line[i] = ('a'.code + java.lang.Long.remainderUnsigned(v, 26L).toInt()).toByte()
        }

        var pos = (r0 and 31L).toInt()
        val kind = ((r0 ushr 8) and 7L).toInt()
        if (kind < 5) {
            if ((kind and 1) == 0) {
                line[pos++] = 'e'.code.toByte()
                line[pos++] = 'r'.code.toByte()
                line[pos++] = 'r'.code.toByte()
            } else {
                line[pos++] = 'w'.code.toByte()
                line[pos++] = 'a'.code.toByte()
                line[pos++] = 'r'.code.toByte()
                line[pos++] = 'n'.code.toByte()
            }
            line[pos++] = ('0'.code + java.lang.Long.remainderUnsigned(r1, 10L).toInt()).toByte()
            line[pos++] = ('0'.code + java.lang.Long.remainderUnsigned(r1 ushr 4, 10L).toInt()).toByte()
            line[pos++] = if (kind == 4) '_'.code.toByte() else ':'.code.toByte()
            line[pos++] = 's'.code.toByte()
            line[pos++] = 'h'.code.toByte()
            line[pos++] = 'd'.code.toByte()
            val tail = (r1 and 3L).toInt()
            if (tail == 0) {
                line[pos++] = 'd'.code.toByte()
                line[pos++] = 'x'.code.toByte()
            } else if (tail == 1) {
                line[pos++] = 'v'.code.toByte()
                line[pos++] = 'k'.code.toByte()
            } else {
                line[pos++] = 'g'.code.toByte()
                line[pos++] = 'l'.code.toByte()
            }
            line[pos++] = hex[((r1 ushr 8) and 15L).toInt()]
            line[pos++] = hex[((r1 ushr 12) and 15L).toInt()]
        }

        if (matcher.match(line, LINE_LEN)) {
            matches++
            checksum = (checksum xor idx.toLong()) * fnvPrime
        }
    }

    println("RESULT=$matches:${java.lang.Long.toUnsignedString(checksum)}")
}
