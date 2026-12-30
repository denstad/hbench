private fun insertionSort(a: LongArray, lo: Int, hi: Int) {
    var i = lo + 1
    while (i <= hi) {
        val key = a[i]
        var j = i
        while (j > lo && java.lang.Long.compareUnsigned(a[j - 1], key) > 0) {
            a[j] = a[j - 1]
            j--
        }
        a[j] = key
        i++
    }
}

private fun quicksort(a: LongArray, n: Int) {
    if (n <= 1) return
    val stackLo = IntArray(128)
    val stackHi = IntArray(128)
    var sp = 0
    stackLo[sp] = 0
    stackHi[sp] = n - 1
    sp++

    while (sp > 0) {
        sp--
        var lo = stackLo[sp]
        var hi = stackHi[sp]

        while (hi > lo) {
            if (hi - lo <= 16) {
                insertionSort(a, lo, hi)
                break
            }
            val mid = lo + ((hi - lo) ushr 1)
            if (java.lang.Long.compareUnsigned(a[mid], a[lo]) < 0) {
                val t = a[lo]; a[lo] = a[mid]; a[mid] = t
            }
            if (java.lang.Long.compareUnsigned(a[hi], a[lo]) < 0) {
                val t = a[lo]; a[lo] = a[hi]; a[hi] = t
            }
            if (java.lang.Long.compareUnsigned(a[hi], a[mid]) < 0) {
                val t = a[mid]; a[mid] = a[hi]; a[hi] = t
            }
            val pivot = a[mid]

            var i = lo
            var j = hi
            while (true) {
                while (java.lang.Long.compareUnsigned(a[i], pivot) < 0) i++
                while (java.lang.Long.compareUnsigned(a[j], pivot) > 0) j--
                if (i >= j) break
                val t = a[i]
                a[i] = a[j]
                a[j] = t
                i++
                j--
            }

            if (j - lo < hi - (j + 1)) {
                if (j + 1 < hi) {
                    stackLo[sp] = j + 1
                    stackHi[sp] = hi
                    sp++
                }
                hi = j
            } else {
                if (lo < j) {
                    stackLo[sp] = lo
                    stackHi[sp] = j
                    sp++
                }
                lo = j + 1
            }
        }
    }
}

fun main() {
    val n = 2_000_000
    val a = LongArray(n)

    var s = 0x123456789ABCDEF0L
    val add = 0x9E3779B97F4A7C15uL.toLong()
    val mul1 = 0xBF58476D1CE4E5B9uL.toLong()
    val mul2 = 0x94D049BB133111EBuL.toLong()
    for (i in 0 until n) {
        s += add
        var z = s
        z = (z xor (z ushr 30)) * mul1
        z = (z xor (z ushr 27)) * mul2
        a[i] = z xor (z ushr 31)
    }

    quicksort(a, n)

    var ok = 1
    for (i in 1 until n) {
        if (java.lang.Long.compareUnsigned(a[i - 1], a[i]) > 0) {
            ok = 0
            break
        }
    }

    val first = java.lang.Long.toUnsignedString(a[0])
    val middle = java.lang.Long.toUnsignedString(a[n ushr 1])
    val last = java.lang.Long.toUnsignedString(a[n - 1])
    println("RESULT=$ok:$first:$middle:$last")
}
