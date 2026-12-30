struct Parser {
    let buf: UnsafePointer<UInt8>
    let len: Int
    var pos: Int = 0
    var objCount: Int64 = 0
    var strBytes: Int64 = 0
    var intSum: Int64 = 0
    var decSum: Int64 = 0
    var trueCount: Int64 = 0

    @inline(__always)
    mutating func skipWs() {
        while pos < len {
            let c = buf[pos]
            if c == 32 || c == 10 || c == 13 || c == 9 {
                pos &+= 1
            } else {
                break
            }
        }
    }

    @inline(__always)
    mutating func parseString() {
        pos &+= 1
        while pos < len {
            let c = buf[pos]
            pos &+= 1
            if c == 34 {
                return
            }
            if c == 92 && pos < len {
                pos &+= 1
                strBytes &+= 1
            } else {
                strBytes &+= 1
            }
        }
    }

    mutating func parseObject() {
        objCount &+= 1
        pos &+= 1
        skipWs()
        if pos < len && buf[pos] == 125 {
            pos &+= 1
            return
        }
        while pos < len {
            skipWs()
            parseString()
            skipWs()
            if pos < len && buf[pos] == 58 {
                pos &+= 1
            }
            parseValue()
            skipWs()
            if pos < len && buf[pos] == 44 {
                pos &+= 1
            } else if pos < len && buf[pos] == 125 {
                pos &+= 1
                return
            } else {
                return
            }
        }
    }

    mutating func parseArray() {
        pos &+= 1
        skipWs()
        if pos < len && buf[pos] == 93 {
            pos &+= 1
            return
        }
        while pos < len {
            parseValue()
            skipWs()
            if pos < len && buf[pos] == 44 {
                pos &+= 1
            } else if pos < len && buf[pos] == 93 {
                pos &+= 1
                return
            } else {
                return
            }
        }
    }

    @inline(__always)
    mutating func parseNumber() {
        var sign: Int64 = 1
        if pos < len && buf[pos] == 45 {
            sign = -1
            pos &+= 1
        }
        var iv: Int64 = 0
        while pos < len {
            let c = buf[pos]
            if c >= 48 && c <= 57 {
                iv = iv &* 10 &+ Int64(c &- 48)
                pos &+= 1
            } else {
                break
            }
        }
        if pos < len && buf[pos] == 46 {
            pos &+= 1
            var frac: Int64 = 0
            var digits = 0
            while pos < len {
                let c = buf[pos]
                if c >= 48 && c <= 57 {
                    if digits < 2 {
                        frac = frac &* 10 &+ Int64(c &- 48)
                        digits &+= 1
                    }
                    pos &+= 1
                } else {
                    break
                }
            }
            while digits < 2 {
                frac &*= 10
                digits &+= 1
            }
            decSum &+= sign &* (iv &* 100 &+ frac)
        } else {
            intSum &+= sign &* iv
        }
    }

    mutating func parseValue() {
        skipWs()
        if pos >= len {
            return
        }
        let c = buf[pos]
        if c == 123 {
            parseObject()
        } else if c == 91 {
            parseArray()
        } else if c == 34 {
            parseString()
        } else if c == 116 {
            trueCount &+= 1
            pos &+= 4
        } else if c == 102 {
            pos &+= 5
        } else if c == 110 {
            pos &+= 4
        } else {
            parseNumber()
        }
    }
}

@inline(__always)
func appendBytes(_ dst: UnsafeMutablePointer<UInt8>, _ pos: Int, _ bytes: [UInt8]) -> Int {
    var p = pos
    for b in bytes {
        dst[p] = b
        p &+= 1
    }
    return p
}

@inline(__always)
func appendI64(_ dst: UnsafeMutablePointer<UInt8>, _ pos: Int, _ v0: Int64) -> Int {
    var p = pos
    var v = v0
    if v < 0 {
        dst[p] = 45
        p &+= 1
        v = -v
    }
    if v == 0 {
        dst[p] = 48
        return p &+ 1
    }
    var tmp: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
              UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
              UInt8, UInt8, UInt8, UInt8) = (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)
    var n = 0
    withUnsafeMutableBytes(of: &tmp) { raw in
        let ptr = raw.baseAddress!.assumingMemoryBound(to: UInt8.self)
        while v > 0 {
            ptr[n] = UInt8(48 &+ Int(v % 10))
            v /= 10
            n &+= 1
        }
        while n > 0 {
            n &-= 1
            dst[p] = ptr[n]
            p &+= 1
        }
    }
    return p
}

func runMain() {
    let count: Int64 = 100_000
    let cap = Int(count) * 128 + 64
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: cap)
    defer { buf.deallocate() }

    let sId = Array("{\"id\":".utf8)
    let sActTrue = Array(",\"active\":true,\"score\":".utf8)
    let sActFalse = Array(",\"active\":false,\"score\":".utf8)
    let sTagAlpha = Array(",\"tags\":[\"alpha\",".utf8)
    let sTagGamma = Array(",\"tags\":[\"gamma\",".utf8)
    let sTagBeta = Array("\"beta\"],\"meta\":{\"x\":".utf8)
    let sTagDelta = Array("\"delta\"],\"meta\":{\"x\":".utf8)
    let sY = Array(",\"y\":".utf8)
    let sEnd = Array("}}".utf8)

    var pos = 0
    buf[pos] = 91
    pos &+= 1
    var i: Int64 = 0
    while i < count {
        if i > 0 {
            buf[pos] = 44
            pos &+= 1
        }
        pos = appendBytes(buf, pos, sId)
        pos = appendI64(buf, pos, i)
        pos = appendBytes(buf, pos, (i % 3 != 0) ? sActTrue : sActFalse)
        pos = appendI64(buf, pos, (i * 17) % 1000)
        buf[pos] = 46
        pos &+= 1
        let frac = (i * 31) % 100
        if frac < 10 {
            buf[pos] = 48
            pos &+= 1
        }
        pos = appendI64(buf, pos, frac)
        pos = appendBytes(buf, pos, (i & 1) == 0 ? sTagAlpha : sTagGamma)
        pos = appendBytes(buf, pos, (i & 2) == 0 ? sTagBeta : sTagDelta)
        pos = appendI64(buf, pos, (i * 13) % 500)
        pos = appendBytes(buf, pos, sY)
        pos = appendI64(buf, pos, -((i * 7) % 500))
        pos = appendBytes(buf, pos, sEnd)
        i &+= 1
    }
    buf[pos] = 93
    pos &+= 1

    var p = Parser(buf: buf, len: pos)
    p.parseValue()

    print("RESULT=\(p.objCount):\(p.strBytes):\(p.intSum):\(p.decSum):\(p.trueCount)")
}

runMain()
