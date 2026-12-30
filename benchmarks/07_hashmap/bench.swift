@inline(__always)
func mix64(_ x0: UInt64) -> UInt64 {
    var x = x0 &+ 0x9E3779B97F4A7C15
    x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
    x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
    return x ^ (x >> 31)
}

struct HashMap {
    var keys: UnsafeMutablePointer<UInt64>
    var vals: UnsafeMutablePointer<UInt64>
    var states: UnsafeMutablePointer<UInt8>
    var cap: Int
    var count: Int
    var used: Int

    init(cap: Int) {
        self.keys = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        self.vals = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        self.states = UnsafeMutablePointer<UInt8>.allocate(capacity: cap)
        self.states.initialize(repeating: 0, count: cap)
        self.cap = cap
        self.count = 0
        self.used = 0
    }

    func dealloc() {
        keys.deallocate()
        vals.deallocate()
        states.deallocate()
    }

    mutating func rehash(_ newCap: Int) {
        let ok = keys
        let ov = vals
        let os = states
        let ocap = cap

        keys = UnsafeMutablePointer<UInt64>.allocate(capacity: newCap)
        vals = UnsafeMutablePointer<UInt64>.allocate(capacity: newCap)
        states = UnsafeMutablePointer<UInt8>.allocate(capacity: newCap)
        states.initialize(repeating: 0, count: newCap)
        cap = newCap
        count = 0
        used = 0

        var i = 0
        while i < ocap {
            if os[i] == 1 {
                put(ok[i], ov[i])
            }
            i &+= 1
        }
        ok.deallocate()
        ov.deallocate()
        os.deallocate()
    }

    mutating func put(_ key: UInt64, _ val: UInt64) {
        if (used &+ 1) &* 10 >= cap &* 7 {
            let nextCap = (count &* 2 < cap) ? cap : (cap &* 2)
            rehash(nextCap)
        }
        let mask = cap &- 1
        var idx = Int(truncatingIfNeeded: mix64(key)) & mask
        var firstTomb = -1
        while true {
            let st = states[idx]
            if st == 0 {
                let target = firstTomb != -1 ? firstTomb : idx
                if firstTomb == -1 {
                    used &+= 1
                }
                keys[target] = key
                vals[target] = val
                states[target] = 1
                count &+= 1
                return
            }
            if st == 1 && keys[idx] == key {
                vals[idx] = val
                return
            }
            if st == 2 && firstTomb == -1 {
                firstTomb = idx
            }
            idx = (idx &+ 1) & mask
        }
    }

    @inline(__always)
    func get(_ key: UInt64) -> (Bool, UInt64) {
        let mask = cap &- 1
        var idx = Int(truncatingIfNeeded: mix64(key)) & mask
        while true {
            let st = states[idx]
            if st == 0 {
                return (false, 0)
            }
            if st == 1 && keys[idx] == key {
                return (true, vals[idx])
            }
            idx = (idx &+ 1) & mask
        }
    }

    @inline(__always)
    mutating func del(_ key: UInt64) {
        let mask = cap &- 1
        var idx = Int(truncatingIfNeeded: mix64(key)) & mask
        while true {
            let st = states[idx]
            if st == 0 {
                return
            }
            if st == 1 && keys[idx] == key {
                states[idx] = 2
                count &-= 1
                return
            }
            idx = (idx &+ 1) & mask
        }
    }
}

func runMain() {
    var m = HashMap(cap: 16)
    defer { m.dealloc() }

    var i: UInt64 = 0
    while i < 1_500_000 {
        m.put(mix64(i &+ 1), i &* 3 &+ 7)
        i &+= 1
    }
    i = 0
    while i < 500_000 {
        m.del(mix64(i &+ 1))
        i &+= 1
    }
    i = 1_500_000
    while i < 2_000_000 {
        m.put(mix64(i &+ 1), i &* 3 &+ 7)
        i &+= 1
    }

    var found: UInt64 = 0
    var vsum: UInt64 = 0
    i = 0
    while i < 2_000_000 {
        let (ok, v) = m.get(mix64(i &+ 1))
        if ok {
            found &+= 1
            vsum &+= v
        }
        i &+= 1
    }

    print("RESULT=\(m.count):\(found):\(vsum)")
}

runMain()
