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
    val minDepth = 4
    val maxDepth = 16
    val stretchDepth = maxDepth + 1

    val stretch = makeTree(stretchDepth)
    val stretchCheck = checkTree(stretch)

    val longLived = makeTree(maxDepth)

    var totalCheck = 0L
    var depth = minDepth
    while (depth <= maxDepth) {
        val iterations = 1 shl (maxDepth - depth + minDepth)
        var check = 0L
        for (i in 0 until iterations) {
            val t = makeTree(depth)
            check += checkTree(t)
        }
        totalCheck += check
        depth += 2
    }

    val longCheck = checkTree(longLived)
    println("RESULT=$stretchCheck:$totalCheck:$longCheck")
}
