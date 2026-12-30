import Glibc

@inline(__always)
func rotr32(_ x: UInt32, _ n: UInt32) -> UInt32 {
    (x &>> n) | (x &<< (32 &- n))
}

struct Sha256 {
    var h0: UInt32 = 0x6a09e667
    var h1: UInt32 = 0xbb67ae85
    var h2: UInt32 = 0x3c6ef372
    var h3: UInt32 = 0xa54ff53a
    var h4: UInt32 = 0x510e527f
    var h5: UInt32 = 0x9b05688c
    var h6: UInt32 = 0x1f83d9ab
    var h7: UInt32 = 0x5be0cd19
    let buf: UnsafeMutablePointer<UInt8>
    let w: UnsafeMutablePointer<UInt32>
    let k: UnsafePointer<UInt32>
    var bufLen: Int = 0
    var totalLen: UInt64 = 0

    init(k: UnsafePointer<UInt32>) {
        self.buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
        self.w = UnsafeMutablePointer<UInt32>.allocate(capacity: 64)
        self.k = k
    }

    func dealloc() {
        buf.deallocate()
        w.deallocate()
    }

    mutating func compress(_ blk: UnsafePointer<UInt8>) {
        var i = 0
        while i < 16 {
            let off = i << 2
            w[i] = (UInt32(blk[off]) << 24)
                | (UInt32(blk[off &+ 1]) << 16)
                | (UInt32(blk[off &+ 2]) << 8)
                | UInt32(blk[off &+ 3])
            i &+= 1
        }
        while i < 64 {
            let w15 = w[i &- 15]
            let w2 = w[i &- 2]
            let s0 = rotr32(w15, 7) ^ rotr32(w15, 18) ^ (w15 >> 3)
            let s1 = rotr32(w2, 17) ^ rotr32(w2, 19) ^ (w2 >> 10)
            w[i] = w[i &- 16] &+ s0 &+ w[i &- 7] &+ s1
            i &+= 1
        }

        var a = h0, b = h1, c = h2, d = h3
        var e = h4, f = h5, g = h6, h = h7

        i = 0
        while i < 64 {
            let s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
            let ch = (e & f) ^ ((~e) & g)
            let t1 = h &+ s1 &+ ch &+ k[i] &+ w[i]
            let s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let t2 = s0 &+ maj
            h = g; g = f; f = e; e = d &+ t1
            d = c; c = b; b = a; a = t1 &+ t2
            i &+= 1
        }

        h0 &+= a; h1 &+= b; h2 &+= c; h3 &+= d
        h4 &+= e; h5 &+= f; h6 &+= g; h7 &+= h
    }

    mutating func update(_ data: UnsafePointer<UInt8>, _ len: Int) {
        totalLen &+= UInt64(len)
        var off = 0
        if bufLen > 0 {
            let need = 64 &- bufLen
            let take = len < need ? len : need
            memcpy(buf.advanced(by: bufLen), data, take)
            bufLen &+= take
            off &+= take
            if bufLen == 64 {
                compress(buf)
                bufLen = 0
            }
        }
        while off &+ 64 <= len {
            compress(data.advanced(by: off))
            off &+= 64
        }
        if off < len {
            let rem = len &- off
            memcpy(buf.advanced(by: bufLen), data.advanced(by: off), rem)
            bufLen &+= rem
        }
    }

    mutating func finish() -> [UInt8] {
        let bits = totalLen &* 8
        buf[bufLen] = 0x80
        bufLen &+= 1
        if bufLen > 56 {
            while bufLen < 64 {
                buf[bufLen] = 0
                bufLen &+= 1
            }
            compress(buf)
            bufLen = 0
        }
        while bufLen < 56 {
            buf[bufLen] = 0
            bufLen &+= 1
        }
        for i in 0..<8 {
            buf[56 &+ i] = UInt8(truncatingIfNeeded: bits >> UInt64(56 - i * 8))
        }
        compress(buf)
        let hs = [h0, h1, h2, h3, h4, h5, h6, h7]
        var out = [UInt8](repeating: 0, count: 32)
        for i in 0..<8 {
            let v = hs[i]
            out[i * 4] = UInt8(truncatingIfNeeded: v >> 24)
            out[i * 4 + 1] = UInt8(truncatingIfNeeded: v >> 16)
            out[i * 4 + 2] = UInt8(truncatingIfNeeded: v >> 8)
            out[i * 4 + 3] = UInt8(truncatingIfNeeded: v)
        }
        return out
    }
}

func hexString(_ bytes: [UInt8]) -> String {
    let hex: [UInt8] = Array("0123456789abcdef".utf8)
    var chars = [UInt8]()
    chars.reserveCapacity(bytes.count * 2)
    for b in bytes {
        chars.append(hex[Int(b >> 4)])
        chars.append(hex[Int(b & 0x0F)])
    }
    return String(decoding: chars, as: UTF8.self)
}

func runMain() {
    let kArr: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]

    let chunkLen = 1_048_576
    let chunk = UnsafeMutablePointer<UInt8>.allocate(capacity: chunkLen)
    defer { chunk.deallocate() }
    var i = 0
    while i < chunkLen {
        chunk[i] = UInt8(truncatingIfNeeded: ((i &* 31 &+ 17) ^ (i >> 7)) & 0xFF)
        i &+= 1
    }

    let digest: [UInt8] = kArr.withUnsafeBufferPointer { kb in
        var st = Sha256(k: kb.baseAddress!)
        defer { st.dealloc() }
        for _ in 0..<128 {
            st.update(chunk, chunkLen)
        }
        return st.finish()
    }
    print("RESULT=\(hexString(digest))")
}

runMain()
