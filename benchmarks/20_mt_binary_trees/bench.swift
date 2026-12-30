import Glibc

let MIN_DEPTH = 4
let MAX_DEPTH = 16
let ROUNDS = 2
let THREADS = 16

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

struct WorkerArgs {
    var sum: Int64
}

func workerMain(_ raw: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
    let w = raw!.assumingMemoryBound(to: WorkerArgs.self)
    var sum: Int64 = 0
    for _ in 0..<ROUNDS {
        var depth = MIN_DEPTH
        while depth <= MAX_DEPTH {
            let iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) / THREADS
            var i = 0
            while i < iters {
                let t = makeTree(depth)
                sum &+= checkTree(t)
                i &+= 1
            }
            depth += 2
        }
    }
    w.pointee.sum = sum
    return nil
}

func runMain() {
    let stretchDepth = MAX_DEPTH + 1
    let stretchCheck: Int64 = {
        let stretch = makeTree(stretchDepth)
        return checkTree(stretch)
    }()

    let longLived = makeTree(MAX_DEPTH)

    let args = UnsafeMutablePointer<WorkerArgs>.allocate(capacity: THREADS)
    defer { args.deallocate() }
    var threads = [pthread_t](repeating: 0, count: THREADS)

    for t in 0..<THREADS {
        args[t] = WorkerArgs(sum: 0)
        var tid: pthread_t = 0
        if pthread_create(&tid, nil, workerMain, args.advanced(by: t)) != 0 {
            abort()
        }
        threads[t] = tid
    }

    var totalCheck: Int64 = 0
    for t in 0..<THREADS {
        pthread_join(threads[t], nil)
        totalCheck &+= args[t].sum
    }

    let longCheck = checkTree(longLived)
    print("RESULT=\(stretchCheck):\(totalCheck):\(longCheck)")
}

runMain()
