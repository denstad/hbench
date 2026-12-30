import Glibc

@inline(__always)
func loadU32LE(_ p: UnsafePointer<UInt8>) -> UInt32 {
    UInt32(p[0])
        | (UInt32(p[1]) << 8)
        | (UInt32(p[2]) << 16)
        | (UInt32(p[3]) << 24)
}

@inline(__always)
func hash4(_ v: UInt32) -> Int {
    Int((v &* 2654435761) >> 16)
}

func lz77Compress(_ src: UnsafePointer<UInt8>, _ n: Int, _ dst: UnsafeMutablePointer<UInt8>) -> Int {
    let hashSize = 65536
    let maxDist = 32767
    let maxMatch = 131
    let ht = UnsafeMutablePointer<UInt32>.allocate(capacity: hashSize)
    ht.initialize(repeating: 0xFFFFFFFF, count: hashSize)
    defer { ht.deallocate() }

    var ip = 0
    var op = 0
    var litStart = 0

    while ip &+ 4 <= n {
        let h = hash4(loadU32LE(src.advanced(by: ip)))
        let cand = ht[h]
        ht[h] = UInt32(truncatingIfNeeded: ip)

        var bestLen = 0
        var bestDist = 0
        if cand != 0xFFFFFFFF {
            let cIdx = Int(cand)
            if ip > cIdx && (ip &- cIdx) <= maxDist {
                let dist = ip &- cIdx
                var maxL = n &- ip
                if maxL > maxMatch {
                    maxL = maxMatch
                }
                var mlen = 0
                while mlen < maxL && src[cIdx &+ mlen] == src[ip &+ mlen] {
                    mlen &+= 1
                }
                if mlen >= 4 {
                    bestLen = mlen
                    bestDist = dist
                }
            }
        }

        if bestLen >= 4 {
            while litStart < ip {
                var chunk = ip &- litStart
                if chunk > 128 {
                    chunk = 128
                }
                dst[op] = UInt8(chunk &- 1)
                op &+= 1
                memcpy(dst.advanced(by: op), src.advanced(by: litStart), chunk)
                op &+= chunk
                litStart &+= chunk
            }
            dst[op] = UInt8(128 &+ (bestLen &- 4))
            dst[op &+ 1] = UInt8(bestDist & 0xFF)
            dst[op &+ 2] = UInt8((bestDist >> 8) & 0xFF)
            op &+= 3

            let nextIp = ip &+ bestLen
            var cur = ip &+ 1
            while cur < nextIp && cur &+ 4 <= n {
                ht[hash4(loadU32LE(src.advanced(by: cur)))] = UInt32(truncatingIfNeeded: cur)
                cur &+= 1
            }
            ip = nextIp
            litStart = ip
        } else {
            ip &+= 1
        }
    }

    while litStart < n {
        var chunk = n &- litStart
        if chunk > 128 {
            chunk = 128
        }
        dst[op] = UInt8(chunk &- 1)
        op &+= 1
        memcpy(dst.advanced(by: op), src.advanced(by: litStart), chunk)
        op &+= chunk
        litStart &+= chunk
    }

    return op
}

func lz77Decompress(_ src: UnsafePointer<UInt8>, _ compLen: Int, _ dst: UnsafeMutablePointer<UInt8>) -> Int {
    var ip = 0
    var op = 0
    while ip < compLen {
        let tag = src[ip]
        ip &+= 1
        if tag < 128 {
            let len = Int(tag) &+ 1
            memcpy(dst.advanced(by: op), src.advanced(by: ip), len)
            ip &+= len
            op &+= len
        } else {
            let len = Int(tag &- 128) &+ 4
            let dist = Int(src[ip]) | (Int(src[ip &+ 1]) << 8)
            ip &+= 2
            let matchPos = op &- dist
            var k = 0
            while k < len {
                dst[op &+ k] = dst[matchPos &+ k]
                k &+= 1
            }
            op &+= len
        }
    }
    return op
}

func runMain() {
    let corpusLen = 16 * 1024 * 1024
    let src = UnsafeMutablePointer<UInt8>.allocate(capacity: corpusLen)
    let comp = UnsafeMutablePointer<UInt8>.allocate(capacity: corpusLen + corpusLen / 32 + 64)
    let dec = UnsafeMutablePointer<UInt8>.allocate(capacity: corpusLen)
    defer {
        src.deallocate()
        comp.deallocate()
        dec.deallocate()
    }

    let phrase = Array("GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n".utf8)
    let plen = phrase.count
    phrase.withUnsafeBufferPointer { pb in
        var rng: UInt64 = 0x123456789ABCDEF0
        var pos = 0
        while pos < corpusLen {
            rng &+= 0x9E3779B97F4A7C15
            var z = rng
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            z = z ^ (z >> 31)
            if (z & 3) != 0 {
                var take = corpusLen &- pos
                if take > plen {
                    take = plen
                }
                memcpy(src.advanced(by: pos), pb.baseAddress!, take)
                if take > 12 {
                    src[pos &+ 11] = UInt8(48 &+ Int((z >> 4) & 7))
                }
                pos &+= take
            } else {
                var run = 8 &+ Int((z >> 8) & 15)
                if run > corpusLen &- pos {
                    run = corpusLen &- pos
                }
                var k = 0
                while k < run {
                    let shift = UInt64((k & 7) << 3)
                    src[pos &+ k] = UInt8(truncatingIfNeeded: (z &>> shift) ^ UInt64(pos &+ k))
                    k &+= 1
                }
                pos &+= run
            }
        }
    }

    let compLen = lz77Compress(src, corpusLen, comp)
    let decLen = lz77Decompress(comp, compLen, dec)
    if decLen != corpusLen || memcmp(src, dec, corpusLen) != 0 {
        abort()
    }

    var h: UInt64 = 14695981039346656037
    var i = 0
    while i < corpusLen {
        h = (h ^ UInt64(dec[i])) &* 1099511628211
        i &+= 1
    }

    print("RESULT=\(compLen):\(h)")
}

runMain()
