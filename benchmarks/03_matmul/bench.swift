func runMatmul(_ n: Int) -> (Int64, Int64) {
    let nn = n * n
    let a = UnsafeMutablePointer<Double>.allocate(capacity: nn)
    let b = UnsafeMutablePointer<Double>.allocate(capacity: nn)
    let c = UnsafeMutablePointer<Double>.allocate(capacity: nn)
    c.initialize(repeating: 0.0, count: nn)
    defer {
        a.deallocate()
        b.deallocate()
        c.deallocate()
    }

    for i in 0..<n {
        let row = i * n
        for j in 0..<n {
            a[row + j] = (Double((i * 131 + j * 17) % 1024) - 512.0) / 512.0
            b[row + j] = (Double((i * 37 + j * 97) % 1024) - 512.0) / 512.0
        }
    }

    var i = 0
    while i < n {
        let ci = c.advanced(by: i * n)
        let ai = a.advanced(by: i * n)
        var k = 0
        while k < n {
            let aik = ai[k]
            let bk = b.advanced(by: k * n)
            var j = 0
            while j < n {
                ci[j] += aik * bk[j]
                j &+= 1
            }
            k &+= 1
        }
        i &+= 1
    }

    var trace = 0.0
    for i in 0..<n {
        trace += c[i * n + i]
    }
    var sample = 0.0
    var idx = 0
    while idx < nn {
        sample += c[idx]
        idx &+= 7
    }

    let tr = Int64(trace * 1_000_000.0 + (trace < 0.0 ? -0.5 : 0.5))
    let sp = Int64(sample * 1_000_000.0 + (sample < 0.0 ? -0.5 : 0.5))
    return (tr, sp)
}

func runMain() {
    let (tr, sp) = runMatmul(512)
    print("RESULT=\(tr):\(sp)")
}

runMain()
