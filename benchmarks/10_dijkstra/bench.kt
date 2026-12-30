private const val NUM_NODES = 200_000
private const val DEG = 6
private const val NUM_EDGES = NUM_NODES * DEG
private const val INF_DIST = 0x3fffffffffffffffL

private class MinHeap {
    var dist = LongArray(1024)
    var node = IntArray(1024)
    var len = 0
    var topDist = 0L
    var topNode = 0

    fun push(d: Long, nd: Int) {
        if (len == dist.size) {
            val ncap = dist.size * 2
            dist = dist.copyOf(ncap)
            node = node.copyOf(ncap)
        }
        var i = len++
        val hd = dist
        val hn = node
        while (i > 0) {
            val p = (i - 1) ushr 1
            if (hd[p] <= d) break
            hd[i] = hd[p]
            hn[i] = hn[p]
            i = p
        }
        hd[i] = d
        hn[i] = nd
    }

    fun pop() {
        val hd = dist
        val hn = node
        topDist = hd[0]
        topNode = hn[0]
        val n = --len
        if (n > 0) {
            val lastD = hd[n]
            val lastN = hn[n]
            var i = 0
            while (true) {
                val l = (i shl 1) + 1
                if (l >= n) break
                val r = l + 1
                val c = if (r < n && hd[r] < hd[l]) r else l
                if (lastD <= hd[c]) break
                hd[i] = hd[c]
                hn[i] = hn[c]
                i = c
            }
            hd[i] = lastD
            hn[i] = lastN
        }
    }
}

fun main() {
    val to = IntArray(NUM_EDGES)
    val wt = IntArray(NUM_EDGES)
    val dist = LongArray(NUM_NODES)

    var rng = 0x123456789abcdef0L
    val add = 0x9e3779b97f4a7c15uL.toLong()
    val mul1 = 0xbf58476d1ce4e5b9uL.toLong()
    val mul2 = 0x94d049bb133111ebuL.toLong()

    fun nextRng(): Long {
        rng += add
        var z = rng
        z = (z xor (z ushr 30)) * mul1
        z = (z xor (z ushr 27)) * mul2
        return z xor (z ushr 31)
    }

    val numNodesL = NUM_NODES.toLong()
    for (u in 0 until NUM_NODES) {
        val base = u * DEG
        to[base] = if (u + 1 < NUM_NODES) u + 1 else 0
        wt[base] = java.lang.Long.remainderUnsigned(nextRng(), 997L).toInt() + 1
        for (k in 1 until DEG) {
            val r1 = nextRng()
            val r2 = nextRng()
            to[base + k] = java.lang.Long.remainderUnsigned(r1, numNodesL).toInt()
            wt[base + k] = java.lang.Long.remainderUnsigned(r2, 997L).toInt() + 1
        }
    }

    val heap = MinHeap()
    var checksum = 0L
    var maxDist = 0L

    for (src in 0 until 3) {
        dist.fill(INF_DIST)
        heap.len = 0
        dist[src] = 0L
        heap.push(0L, src)

        while (heap.len > 0) {
            heap.pop()
            val curDist = heap.topDist
            val curNode = heap.topNode
            if (curDist > dist[curNode]) continue
            val base = curNode * DEG
            for (k in 0 until DEG) {
                val v = to[base + k]
                val nd = curDist + wt[base + k].toLong()
                if (nd < dist[v]) {
                    dist[v] = nd
                    heap.push(nd, v)
                }
            }
        }

        for (i in 0 until NUM_NODES) {
            val d = dist[i]
            checksum += d
            if (d > maxDist) maxDist = d
        }
    }

    println("RESULT=${java.lang.Long.toUnsignedString(checksum)} ${java.lang.Long.toUnsignedString(maxDist)}")
}
