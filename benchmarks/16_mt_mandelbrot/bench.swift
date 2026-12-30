import Glibc

let WIDTH = 4096
let HEIGHT = 4096
let MAX_ITER = 256
let THREADS = 16

struct WorkerArgs {
    var tid: Int
    var img: UnsafeMutablePointer<UInt8>
    var inside: UInt64
    var iters: UInt64
    var hash: UInt64
}

func workerMain(_ raw: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
    let w = raw!.assumingMemoryBound(to: WorkerArgs.self)
    let tid = w.pointee.tid
    let img = w.pointee.img
    let rowBytes = WIDTH >> 3
    let invW = 2.0 / Double(WIDTH)
    let invH = 2.0 / Double(HEIGHT)
    var inside: UInt64 = 0
    var totalIters: UInt64 = 0
    var xorHash: UInt64 = 0

    var y = tid
    while y < HEIGHT {
        let ci = Double(y) * invH - 1.0
        let row = img.advanced(by: y &* rowBytes)
        var byteAcc: UInt8 = 0
        var rh: UInt64 = 14695981039346656037 ^ (UInt64(y &+ 1) &* 0x9E3779B97F4A7C15)
        var x = 0
        while x < WIDTH {
            let cr = Double(x) * invW - 1.5
            var zr = 0.0
            var zi = 0.0
            var iter = 0
            while iter < MAX_ITER {
                let zr2 = zr * zr
                let zi2 = zi * zi
                if zr2 + zi2 > 4.0 {
                    break
                }
                zi = 2.0 * zr * zi + ci
                zr = zr2 - zi2 + cr
                iter &+= 1
            }
            totalIters &+= UInt64(iter)
            byteAcc &<<= 1
            if iter == MAX_ITER {
                byteAcc |= 1
                inside &+= 1
            }
            if (x & 7) == 7 {
                row[x >> 3] = byteAcc
                rh = (rh ^ UInt64(byteAcc)) &* 1099511628211
                byteAcc = 0
            }
            x &+= 1
        }
        xorHash ^= rh
        y &+= THREADS
    }

    w.pointee.inside = inside
    w.pointee.iters = totalIters
    w.pointee.hash = xorHash
    return nil
}

func runMain() {
    let total = (WIDTH >> 3) * HEIGHT
    let img = UnsafeMutablePointer<UInt8>.allocate(capacity: total)
    defer { img.deallocate() }

    let args = UnsafeMutablePointer<WorkerArgs>.allocate(capacity: THREADS)
    defer { args.deallocate() }
    var threads = [pthread_t](repeating: 0, count: THREADS)

    for i in 0..<THREADS {
        args[i] = WorkerArgs(tid: i, img: img, inside: 0, iters: 0, hash: 0)
        var tid: pthread_t = 0
        if pthread_create(&tid, nil, workerMain, args.advanced(by: i)) != 0 {
            abort()
        }
        threads[i] = tid
    }

    var inside: UInt64 = 0
    var iters: UInt64 = 0
    var hash: UInt64 = 0
    for i in 0..<THREADS {
        pthread_join(threads[i], nil)
        inside &+= args[i].inside
        iters &+= args[i].iters
        hash ^= args[i].hash
    }

    print("RESULT=\(inside):\(iters):\(hash)")
}

runMain()
