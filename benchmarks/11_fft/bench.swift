import Glibc

func fftInplace(_ re: UnsafeMutablePointer<Double>, _ im: UnsafeMutablePointer<Double>, _ n: Int) {
    let pi = 3.14159265358979323846
    var j = 0
    var i = 1
    while i < n {
        var bit = n >> 1
        while (j & bit) != 0 {
            j ^= bit
            bit >>= 1
        }
        j ^= bit
        if i < j {
            let tr = re[i]; re[i] = re[j]; re[j] = tr
            let ti = im[i]; im[i] = im[j]; im[j] = ti
        }
        i &+= 1
    }

    var len = 2
    while len <= n {
        let half = len >> 1
        let ang = -2.0 * pi / Double(len)
        let wlenR = cos(ang)
        let wlenI = sin(ang)
        var start = 0
        while start < n {
            var wr = 1.0
            var wi = 0.0
            var k = 0
            while k < half {
                let u = start &+ k
                let v = u &+ half
                let rv = re[v]
                let iv = im[v]
                let vr = rv * wr - iv * wi
                let vi = rv * wi + iv * wr
                let ur = re[u]
                let ui = im[u]
                re[u] = ur + vr
                im[u] = ui + vi
                re[v] = ur - vr
                im[v] = ui - vi
                let nwr = wr * wlenR - wi * wlenI
                let nwi = wr * wlenI + wi * wlenR
                wr = nwr
                wi = nwi
                k &+= 1
            }
            start &+= len
        }
        len <<= 1
    }
}

func runMain() {
    let fftN = 262_144
    let fftPasses = 12
    let re = UnsafeMutablePointer<Double>.allocate(capacity: fftN)
    let im = UnsafeMutablePointer<Double>.allocate(capacity: fftN)
    defer {
        re.deallocate()
        im.deallocate()
    }

    var sumR = 0.0
    var sumI = 0.0
    var p = 0
    while p < fftPasses {
        var i = 0
        while i < fftN {
            let v1 = (i &* 73 &+ p &* 31 &+ 19) & 1023
            let v2 = (i &* 19 &+ p &* 97 &+ 7) & 1023
            re[i] = (Double(v1) - 512.0) / 512.0
            im[i] = (Double(v2) - 512.0) / 1024.0
            i &+= 1
        }
        fftInplace(re, im, fftN)
        i = 0
        while i < fftN {
            sumR += re[i]
            sumI += im[i]
            i &+= 17
        }
        p &+= 1
    }

    let qr = Int64(sumR * 100.0 + (sumR < 0.0 ? -0.5 : 0.5))
    let qi = Int64(sumI * 100.0 + (sumI < 0.0 ? -0.5 : 0.5))
    print("RESULT=\(qr):\(qi)")
}

runMain()
