import Glibc

let MAT_N = 1024
let THREADS = 16

struct WorkerArgs {
    var r0: Int
    var r1: Int
    var a: UnsafePointer<Double>
    var b: UnsafePointer<Double>
    var c: UnsafeMutablePointer<Double>
}

func workerMain(_ raw: UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer? {
    let w = raw!.assumingMemoryBound(to: WorkerArgs.self)
    let r0 = w.pointee.r0
    let r1 = w.pointee.r1
    let a = w.pointee.a
    let b = w.pointee.b
    let c = w.pointee.c
    let n = MAT_N

    var i = r0
    while i < r1 {
        let ci = c.advanced(by: i &* n)
        var j = 0
        while j < n {
            ci[j] = 0.0
            j &+= 1
        }
        let ai = a.advanced(by: i &* n)
        var k = 0
        while k < n {
            let aik = ai[k]
            let bk = b.advanced(by: k &* n)
            j = 0
            while j < n {
                ci[j] += aik * bk[j]
                j &+= 1
            }
            k &+= 1
        }
        i &+= 1
    }
    return nil
}

func runMain() {
    let n = MAT_N
    let nn = n * n
    let a = UnsafeMutablePointer<Double>.allocate(capacity: nn)
    let b = UnsafeMutablePointer<Double>.allocate(capacity: nn)
    let c = UnsafeMutablePointer<Double>.allocate(capacity: nn)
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

    let args = UnsafeMutablePointer<WorkerArgs>.allocate(capacity: THREADS)
    defer { args.deallocate() }
    var threads = [pthread_t](repeating: 0, count: THREADS)
    let rowsPer = n / THREADS

    for t in 0..<THREADS {
        let r0 = t * rowsPer
        args[t] = WorkerArgs(r0: r0, r1: r0 + rowsPer, a: a, b: b, c: c)
        var tid: pthread_t = 0
        if pthread_create(&tid, nil, workerMain, args.advanced(by: t)) != 0 {
            abort()
        }
        threads[t] = tid
    }
    for t in 0..<THREADS {
        pthread_join(threads[t], nil)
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
    print("RESULT=\(tr):\(sp)")
}

runMain()
