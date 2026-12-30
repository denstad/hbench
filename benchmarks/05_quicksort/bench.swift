@inline(__always)
func insertionSort(_ a: UnsafeMutablePointer<UInt64>, _ lo: Int, _ hi: Int) {
    var i = lo &+ 1
    while i <= hi {
        let key = a[i]
        var j = i
        while j > lo && a[j &- 1] > key {
            a[j] = a[j &- 1]
            j &-= 1
        }
        a[j] = key
        i &+= 1
    }
}

func quicksort(_ a: UnsafeMutablePointer<UInt64>, _ n: Int) {
    if n <= 1 {
        return
    }
    let stackLo = UnsafeMutablePointer<Int>.allocate(capacity: 128)
    let stackHi = UnsafeMutablePointer<Int>.allocate(capacity: 128)
    defer {
        stackLo.deallocate()
        stackHi.deallocate()
    }

    var sp = 0
    stackLo[0] = 0
    stackHi[0] = n &- 1
    sp = 1

    while sp > 0 {
        sp &-= 1
        var lo = stackLo[sp]
        var hi = stackHi[sp]

        while hi > lo {
            if hi &- lo <= 16 {
                insertionSort(a, lo, hi)
                break
            }
            let mid = lo &+ ((hi &- lo) >> 1)
            if a[mid] < a[lo] {
                let t = a[lo]; a[lo] = a[mid]; a[mid] = t
            }
            if a[hi] < a[lo] {
                let t = a[lo]; a[lo] = a[hi]; a[hi] = t
            }
            if a[hi] < a[mid] {
                let t = a[mid]; a[mid] = a[hi]; a[hi] = t
            }
            let pivot = a[mid]

            var i = lo
            var j = hi
            while true {
                while a[i] < pivot { i &+= 1 }
                while a[j] > pivot { j &-= 1 }
                if i >= j {
                    break
                }
                let t = a[i]
                a[i] = a[j]
                a[j] = t
                i &+= 1
                j &-= 1
            }

            if j &- lo < hi &- (j &+ 1) {
                if j &+ 1 < hi {
                    stackLo[sp] = j &+ 1
                    stackHi[sp] = hi
                    sp &+= 1
                }
                hi = j
            } else {
                if lo < j {
                    stackLo[sp] = lo
                    stackHi[sp] = j
                    sp &+= 1
                }
                lo = j &+ 1
            }
        }
    }
}

func runMain() {
    let n = 2_000_000
    let a = UnsafeMutablePointer<UInt64>.allocate(capacity: n)
    defer { a.deallocate() }

    var s: UInt64 = 0x123456789ABCDEF0
    var i = 0
    while i < n {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        a[i] = z ^ (z >> 31)
        i &+= 1
    }

    quicksort(a, n)

    var ok = 1
    i = 1
    while i < n {
        if a[i &- 1] > a[i] {
            ok = 0
            break
        }
        i &+= 1
    }

    print("RESULT=\(ok):\(a[0]):\(a[n >> 1]):\(a[n &- 1])")
}

runMain()
