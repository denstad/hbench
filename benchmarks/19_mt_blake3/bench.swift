import Glibc

typealias CV = (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32)

let IV0: UInt32 = 0x6A09E667
let IV1: UInt32 = 0xBB67AE85
let IV2: UInt32 = 0x3C6EF372
let IV3: UInt32 = 0xA54FF53A
let IV4: UInt32 = 0x510E527F
let IV5: UInt32 = 0x9B05688C
let IV6: UInt32 = 0x1F83D9AB
let IV7: UInt32 = 0x5BE0CD19

let FLAG_CHUNK_START: UInt32 = 1
let FLAG_CHUNK_END: UInt32 = 2
let FLAG_PARENT: UInt32 = 4
let FLAG_ROOT: UInt32 = 8

let THREADS = 16
let CHUNK_BYTES = 4 * 1024 * 1024
let NUM_TASKS = 64

@inline(__always)
func rotr32(_ x: UInt32, _ n: UInt32) -> UInt32 {
    (x &>> n) | (x &<< (32 &- n))
}

@inline(__always)
func loadU32LE(_ p: UnsafePointer<UInt8>, _ off: Int) -> UInt32 {
    UInt32(p[off])
        | (UInt32(p[off &+ 1]) << 8)
        | (UInt32(p[off &+ 2]) << 16)
        | (UInt32(p[off &+ 3]) << 24)
}

@inline(__always)
func gFn(
    _ a: inout UInt32,
    _ b: inout UInt32,
    _ c: inout UInt32,
    _ d: inout UInt32,
    _ mx: UInt32,
    _ my: UInt32
) {
    a = a &+ b &+ mx
    d = rotr32(d ^ a, 16)
    c = c &+ d
    b = rotr32(b ^ c, 12)
    a = a &+ b &+ my
    d = rotr32(d ^ a, 8)
    c = c &+ d
    b = rotr32(b ^ c, 7)
}

@inline(__always)
func blake3Compress(
    _ cv: CV,
    _ w0: UInt32, _ w1: UInt32, _ w2: UInt32, _ w3: UInt32,
    _ w4: UInt32, _ w5: UInt32, _ w6: UInt32, _ w7: UInt32,
    _ w8: UInt32, _ w9: UInt32, _ w10: UInt32, _ w11: UInt32,
    _ w12: UInt32, _ w13: UInt32, _ w14: UInt32, _ w15: UInt32,
    _ counter: UInt64,
    _ blockLen: UInt32,
    _ flags: UInt32
) -> CV {
    var s0 = cv.0, s1 = cv.1, s2 = cv.2, s3 = cv.3
    var s4 = cv.4, s5 = cv.5, s6 = cv.6, s7 = cv.7
    var s8 = IV0, s9 = IV1, s10 = IV2, s11 = IV3
    var s12 = UInt32(truncatingIfNeeded: counter)
    var s13 = UInt32(truncatingIfNeeded: counter >> 32)
    var s14 = blockLen
    var s15 = flags

    var m0 = w0, m1 = w1, m2 = w2, m3 = w3
    var m4 = w4, m5 = w5, m6 = w6, m7 = w7
    var m8 = w8, m9 = w9, m10 = w10, m11 = w11
    var m12 = w12, m13 = w13, m14 = w14, m15 = w15

    var r = 0
    while r < 7 {
        gFn(&s0, &s4, &s8, &s12, m0, m1)
        gFn(&s1, &s5, &s9, &s13, m2, m3)
        gFn(&s2, &s6, &s10, &s14, m4, m5)
        gFn(&s3, &s7, &s11, &s15, m6, m7)
        gFn(&s0, &s5, &s10, &s15, m8, m9)
        gFn(&s1, &s6, &s11, &s12, m10, m11)
        gFn(&s2, &s7, &s8, &s13, m12, m13)
        gFn(&s3, &s4, &s9, &s14, m14, m15)
        if r < 6 {
            (m0, m1, m2, m3, m4, m5, m6, m7, m8, m9, m10, m11, m12, m13, m14, m15) =
                (m2, m6, m3, m10, m7, m0, m4, m13, m1, m11, m12, m5, m9, m14, m15, m8)
        }
        r &+= 1
    }

    return (
        s0 ^ s8, s1 ^ s9, s2 ^ s10, s3 ^ s11,
        s4 ^ s12, s5 ^ s13, s6 ^ s14, s7 ^ s15
    )
}

@inline(__always)
func hashChunk1024(_ chunk: UnsafePointer<UInt8>, _ chunkCounter: UInt64) -> CV {
    var cv: CV = (IV0, IV1, IV2, IV3, IV4, IV5, IV6, IV7)
    var b = 0
    while b < 16 {
        let bp = chunk.advanced(by: b << 6)
        var fl: UInt32 = 0
        if b == 0 { fl |= FLAG_CHUNK_START }
        if b == 15 { fl |= FLAG_CHUNK_END }
        cv = blake3Compress(
            cv,
            loadU32LE(bp, 0), loadU32LE(bp, 4), loadU32LE(bp, 8), loadU32LE(bp, 12),
            loadU32LE(bp, 16), loadU32LE(bp, 20), loadU32LE(bp, 24), loadU32LE(bp, 28),
            loadU32LE(bp, 32), loadU32LE(bp, 36), loadU32LE(bp, 40), loadU32LE(bp, 44),
            loadU32LE(bp, 48), loadU32LE(bp, 52), loadU32LE(bp, 56), loadU32LE(bp, 60),
            chunkCounter, 64, fl
        )
        b &+= 1
    }
    return cv
}

struct WorkerArgs {
    var tid: Int
    var buf: UnsafePointer<UInt8>
    var digests: UnsafeMutablePointer<UInt8>
}

func workerMain(_ raw: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
    let w = raw!.assumingMemoryBound(to: WorkerArgs.self)
    let tid = w.pointee.tid
    let buf = w.pointee.buf
    let digests = w.pointee.digests
    let iv: CV = (IV0, IV1, IV2, IV3, IV4, IV5, IV6, IV7)
    let cvStack = UnsafeMutablePointer<CV>.allocate(capacity: 32)
    defer { cvStack.deallocate() }

    var taskId = tid
    while taskId < NUM_TASKS {
        var stackLen = 0
        var localChunks: UInt64 = 0
        let baseCounter = UInt64(taskId) &* 4096

        var off = 0
        while off < CHUNK_BYTES {
            var newCv = hashChunk1024(buf.advanced(by: off), baseCounter &+ localChunks)
            localChunks &+= 1
            var totalChunks = localChunks
            while (totalChunks & 1) == 0 {
                stackLen &-= 1
                let left = cvStack[stackLen]
                var fl = FLAG_PARENT
                if totalChunks == 4096 && stackLen == 0 {
                    fl |= FLAG_ROOT
                }
                newCv = blake3Compress(
                    iv,
                    left.0, left.1, left.2, left.3, left.4, left.5, left.6, left.7,
                    newCv.0, newCv.1, newCv.2, newCv.3, newCv.4, newCv.5, newCv.6, newCv.7,
                    0, 64, fl
                )
                totalChunks >>= 1
            }
            cvStack[stackLen] = newCv
            stackLen &+= 1
            off &+= 1024
        }

        let dst = digests.advanced(by: taskId << 5)
        let root = cvStack[0]
        let words = (root.0, root.1, root.2, root.3, root.4, root.5, root.6, root.7)
        withUnsafeBytes(of: words) { wb in
            let wp = wb.bindMemory(to: UInt32.self)
            for i in 0..<8 {
                let word = wp[i]
                dst[i * 4 + 0] = UInt8(truncatingIfNeeded: word)
                dst[i * 4 + 1] = UInt8(truncatingIfNeeded: word >> 8)
                dst[i * 4 + 2] = UInt8(truncatingIfNeeded: word >> 16)
                dst[i * 4 + 3] = UInt8(truncatingIfNeeded: word >> 24)
            }
        }
        taskId &+= THREADS
    }
    return nil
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
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: CHUNK_BYTES)
    let digests = UnsafeMutablePointer<UInt8>.allocate(capacity: NUM_TASKS * 32)
    defer {
        buf.deallocate()
        digests.deallocate()
    }

    var i = 0
    while i < CHUNK_BYTES {
        buf[i] = UInt8(truncatingIfNeeded: ((i &* 31 &+ 17) ^ (i >> 7)) & 0xFF)
        i &+= 1
    }

    let args = UnsafeMutablePointer<WorkerArgs>.allocate(capacity: THREADS)
    defer { args.deallocate() }
    var threads = [pthread_t](repeating: 0, count: THREADS)

    for t in 0..<THREADS {
        args[t] = WorkerArgs(tid: t, buf: buf, digests: digests)
        var tid: pthread_t = 0
        if pthread_create(&tid, nil, workerMain, args.advanced(by: t)) != 0 {
            abort()
        }
        threads[t] = tid
    }
    for t in 0..<THREADS {
        pthread_join(threads[t], nil)
    }

    var xorD = [UInt8](repeating: 0, count: 32)
    var fnv: UInt64 = 14695981039346656037
    for t in 0..<NUM_TASKS {
        for k in 0..<32 {
            let b = digests[t * 32 + k]
            xorD[k] ^= b
            fnv = (fnv ^ UInt64(b)) &* 1099511628211
        }
    }

    print("RESULT=\(hexString(xorD)):\(fnv)")
}

runMain()
