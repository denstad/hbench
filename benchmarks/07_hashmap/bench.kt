private fun mix64(x0: Long): Long {
    var x = x0 + 0x9E3779B97F4A7C15uL.toLong()
    x = (x xor (x ushr 30)) * 0xBF58476D1CE4E5B9uL.toLong()
    x = (x xor (x ushr 27)) * 0x94D049BB133111EBuL.toLong()
    return x xor (x ushr 31)
}

private class HashMap(initialCap: Int) {
    var keys = LongArray(initialCap)
    var vals = LongArray(initialCap)
    var states = ByteArray(initialCap)
    var cap = initialCap
    var count = 0
    var used = 0
    var lastVal = 0L

    private fun rehash(newCap: Int) {
        val ok = keys
        val ov = vals
        val os = states
        val ocap = cap
        keys = LongArray(newCap)
        vals = LongArray(newCap)
        states = ByteArray(newCap)
        cap = newCap
        count = 0
        used = 0
        for (i in 0 until ocap) {
            if (os[i].toInt() == 1) {
                put(ok[i], ov[i])
            }
        }
    }

    fun put(key: Long, value: Long) {
        if ((used.toLong() + 1L) * 10L >= cap.toLong() * 7L) {
            val nextCap = if (count * 2 < cap) cap else cap * 2
            rehash(nextCap)
        }
        val mask = cap - 1
        var idx = (mix64(key).toInt()) and mask
        var firstTomb = -1
        while (true) {
            val st = states[idx].toInt()
            if (st == 0) {
                val target = if (firstTomb != -1) firstTomb else idx
                if (firstTomb == -1) used++
                keys[target] = key
                vals[target] = value
                states[target] = 1
                count++
                return
            }
            if (st == 1 && keys[idx] == key) {
                vals[idx] = value
                return
            }
            if (st == 2 && firstTomb == -1) {
                firstTomb = idx
            }
            idx = (idx + 1) and mask
        }
    }

    fun get(key: Long): Boolean {
        val mask = cap - 1
        var idx = (mix64(key).toInt()) and mask
        while (true) {
            val st = states[idx].toInt()
            if (st == 0) return false
            if (st == 1 && keys[idx] == key) {
                lastVal = vals[idx]
                return true
            }
            idx = (idx + 1) and mask
        }
    }

    fun del(key: Long): Boolean {
        val mask = cap - 1
        var idx = (mix64(key).toInt()) and mask
        while (true) {
            val st = states[idx].toInt()
            if (st == 0) return false
            if (st == 1 && keys[idx] == key) {
                states[idx] = 2
                count--
                return true
            }
            idx = (idx + 1) and mask
        }
    }
}

fun main() {
    val m = HashMap(16)

    for (i in 0L until 1_500_000L) {
        m.put(mix64(i + 1L), i * 3L + 7L)
    }
    for (i in 0L until 500_000L) {
        m.del(mix64(i + 1L))
    }
    for (i in 1_500_000L until 2_000_000L) {
        m.put(mix64(i + 1L), i * 3L + 7L)
    }

    var found = 0L
    var vsum = 0L
    for (i in 0L until 2_000_000L) {
        if (m.get(mix64(i + 1L))) {
            found++
            vsum += m.lastVal
        }
    }

    println("RESULT=${m.count}:$found:${java.lang.Long.toUnsignedString(vsum)}")
}
