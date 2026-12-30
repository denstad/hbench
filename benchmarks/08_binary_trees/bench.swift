final class Node {
    let left: Node?
    let right: Node?

    init(left: Node?, right: Node?) {
        self.left = left
        self.right = right
    }
}

func makeTree(_ depth: Int) -> Node {
    if depth > 0 {
        return Node(left: makeTree(depth &- 1), right: makeTree(depth &- 1))
    }
    return Node(left: nil, right: nil)
}

func checkTree(_ n: Node) -> Int64 {
    if let l = n.left, let r = n.right {
        return 1 &+ checkTree(l) &+ checkTree(r)
    }
    return 1
}

func runMain() {
    let minDepth = 4
    let maxDepth = 16
    let stretchDepth = maxDepth + 1

    let stretchCheck: Int64 = {
        let stretch = makeTree(stretchDepth)
        return checkTree(stretch)
    }()

    let longLived = makeTree(maxDepth)

    var totalCheck: Int64 = 0
    var depth = minDepth
    while depth <= maxDepth {
        let iterations = 1 << (maxDepth - depth + minDepth)
        var check: Int64 = 0
        var i = 0
        while i < iterations {
            let t = makeTree(depth)
            check &+= checkTree(t)
            i &+= 1
        }
        totalCheck &+= check
        depth += 2
    }

    let longCheck = checkTree(longLived)
    print("RESULT=\(stretchCheck):\(totalCheck):\(longCheck)")
}

runMain()
