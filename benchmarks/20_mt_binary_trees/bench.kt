private const val MIN_DEPTH = 4
private const val MAX_DEPTH = 16
private const val ROUNDS = 2
private const val THREADS = 16

private class Node(val left: Node?, val right: Node?)

private fun makeTree(depth: Int): Node {
    return if (depth > 0) {
        Node(makeTree(depth - 1), makeTree(depth - 1))
    } else {
        Node(null, null)
    }
}

private fun checkTree(n: Node): Long {
    val l = n.left ?: return 1L
    return 1L + checkTree(l) + checkTree(n.right!!)
}

fun main() {
    val stretchDepth = MAX_DEPTH + 1
    val stretch = makeTree(stretchDepth)
    val stretchCheck = checkTree(stretch)

    val longLived = makeTree(MAX_DEPTH)

    val sums = LongArray(THREADS)
    val threads = Array(THREADS) { tid ->
        Thread {
            var sum = 0L
            for (r in 0 until ROUNDS) {
                var depth = MIN_DEPTH
                while (depth <= MAX_DEPTH) {
                    val iters = (1 shl (MAX_DEPTH - depth + MIN_DEPTH)) / THREADS
                    for (i in 0 until iters) {
                        val t = makeTree(depth)
                        sum += checkTree(t)
                    }
                    depth += 2
                }
            }
            sums[tid] = sum
        }
    }

    for (th in threads) th.start()
    var totalCheck = 0L
    for (t in 0 until THREADS) {
        threads[t].join()
        totalCheck += sums[t]
    }

    val longCheck = checkTree(longLived)
    println("RESULT=$stretchCheck:$totalCheck:$longCheck")
}
