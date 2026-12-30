import Glibc

func runSieve(_ limit: Int) -> (UInt64, UInt64) {
    let maxK = (limit - 1) >> 1
    let nbytes = (maxK >> 3) + 1
    let bits = UnsafeMutablePointer<UInt8>.allocate(capacity: nbytes)
    bits.initialize(repeating: 0, count: nbytes)
    defer { bits.deallocate() }

    var k = 1
    while true {
        let p = (k << 1) + 1
        if p * p > limit {
            break
        }
        if ((bits[k >> 3] &>> UInt8(k & 7)) & 1) == 0 {
            var j = (p * p - 1) >> 1
            while j <= maxK {
                bits[j >> 3] |= UInt8(1) &<< UInt8(j & 7)
                j &+= p
            }
        }
        k &+= 1
    }

    var count: UInt64 = 1
    var xsum: UInt64 = 2
    var i = 1
    while i <= maxK {
        if ((bits[i >> 3] &>> UInt8(i & 7)) & 1) == 0 {
            count &+= 1
            xsum ^= UInt64((i << 1) + 1)
        }
        i &+= 1
    }
    return (count, xsum)
}

func runMain() {
    let (count, xsum) = runSieve(100_000_000)
    print("RESULT=\(count):\(xsum)")
}

runMain()
