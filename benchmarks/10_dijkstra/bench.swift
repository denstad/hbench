@inline(__always)
func splitmix64(_ state: inout UInt64) -> UInt64 {
    state &+= 0x9e3779b97f4a7c15
    var z = state
    z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
    z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
    return z ^ (z >> 31)
}

struct HeapItem {
    var dist: UInt64
    var node: UInt32
}

struct MinHeap {
    var buf: UnsafeMutablePointer<HeapItem>
    var len: Int = 0
    var cap: Int

    init(cap: Int) {
        self.buf = UnsafeMutablePointer<HeapItem>.allocate(capacity: cap)
        self.cap = cap
    }

    func dealloc() {
        buf.deallocate()
    }

    @inline(__always)
    mutating func push(_ dist: UInt64, _ node: UInt32) {
        if len == cap {
            let ncap = cap << 1
            let nbuf = UnsafeMutablePointer<HeapItem>.allocate(capacity: ncap)
            nbuf.initialize(from: buf, count: len)
            buf.deallocate()
            buf = nbuf
            cap = ncap
        }
        var i = len
        len &+= 1
        while i > 0 {
            let p = (i &- 1) >> 1
            if buf[p].dist <= dist {
                break
            }
            buf[i] = buf[p]
            i = p
        }
        buf[i] = HeapItem(dist: dist, node: node)
    }

    @inline(__always)
    mutating func pop() -> HeapItem {
        let top = buf[0]
        len &-= 1
        let n = len
        if n > 0 {
            let last = buf[n]
            var i = 0
            while true {
                let l = (i << 1) &+ 1
                if l >= n {
                    break
                }
                let r = l &+ 1
                let c = (r < n && buf[r].dist < buf[l].dist) ? r : l
                if last.dist <= buf[c].dist {
                    break
                }
                buf[i] = buf[c]
                i = c
            }
            buf[i] = last
        }
        return top
    }
}

func runMain() {
    let numNodes = 200_000
    let deg = 6
    let numEdges = numNodes * deg
    let infDist: UInt64 = 0x3fffffffffffffff

    let to = UnsafeMutablePointer<UInt32>.allocate(capacity: numEdges)
    let wt = UnsafeMutablePointer<UInt32>.allocate(capacity: numEdges)
    let dist = UnsafeMutablePointer<UInt64>.allocate(capacity: numNodes)
    defer {
        to.deallocate()
        wt.deallocate()
        dist.deallocate()
    }

    var rng: UInt64 = 0x123456789abcdef0
    var u = 0
    while u < numNodes {
        let base = u &* deg
        to[base] = (u &+ 1 < numNodes) ? UInt32(u &+ 1) : 0
        wt[base] = UInt32((splitmix64(&rng) % 997) &+ 1)
        var k = 1
        while k < deg {
            let r1 = splitmix64(&rng)
            let r2 = splitmix64(&rng)
            to[base &+ k] = UInt32(r1 % UInt64(numNodes))
            wt[base &+ k] = UInt32((r2 % 997) &+ 1)
            k &+= 1
        }
        u &+= 1
    }

    var heap = MinHeap(cap: 1024)
    defer { heap.dealloc() }
    var checksum: UInt64 = 0
    var maxDist: UInt64 = 0

    for src: UInt32 in 0..<3 {
        var i = 0
        while i < numNodes {
            dist[i] = infDist
            i &+= 1
        }
        heap.len = 0
        dist[Int(src)] = 0
        heap.push(0, src)

        while heap.len > 0 {
            let cur = heap.pop()
            if cur.dist > dist[Int(cur.node)] {
                continue
            }
            let base = Int(cur.node) &* deg
            var k = 0
            while k < deg {
                let v = to[base &+ k]
                let nd = cur.dist &+ UInt64(wt[base &+ k])
                if nd < dist[Int(v)] {
                    dist[Int(v)] = nd
                    heap.push(nd, v)
                }
                k &+= 1
            }
        }

        i = 0
        while i < numNodes {
            let d = dist[i]
            checksum &+= d
            if d > maxDist {
                maxDist = d
            }
            i &+= 1
        }
    }

    print("RESULT=\(checksum) \(maxDist)")
}

runMain()
