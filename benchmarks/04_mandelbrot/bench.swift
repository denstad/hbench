func runMandelbrot(_ w: Int, _ h: Int, _ maxIter: Int) -> (UInt64, UInt64) {
    let rowBytes = w >> 3
    let total = rowBytes * h
    let img = UnsafeMutablePointer<UInt8>.allocate(capacity: total)
    img.initialize(repeating: 0, count: total)
    defer { img.deallocate() }

    var inside: UInt64 = 0
    let invW = 2.0 / Double(w)
    let invH = 2.0 / Double(h)

    var y = 0
    while y < h {
        let ci = Double(y) * invH - 1.0
        let row = img.advanced(by: y * rowBytes)
        var byteAcc: UInt8 = 0
        var x = 0
        while x < w {
            let cr = Double(x) * invW - 1.5
            var zr = 0.0
            var zi = 0.0
            var iter = 0
            while iter < maxIter {
                let zr2 = zr * zr
                let zi2 = zi * zi
                if zr2 + zi2 > 4.0 {
                    break
                }
                zi = 2.0 * zr * zi + ci
                zr = zr2 - zi2 + cr
                iter &+= 1
            }
            byteAcc &<<= 1
            if iter == maxIter {
                byteAcc |= 1
                inside &+= 1
            }
            if (x & 7) == 7 {
                row[x >> 3] = byteAcc
                byteAcc = 0
            }
            x &+= 1
        }
        y &+= 1
    }

    var hash: UInt64 = 14695981039346656037
    var i = 0
    while i < total {
        hash = (hash ^ UInt64(img[i])) &* 1099511628211
        i &+= 1
    }
    return (inside, hash)
}

func runMain() {
    let (inside, hash) = runMandelbrot(2048, 2048, 256)
    print("RESULT=\(inside):\(hash)")
}

runMain()
