module Bench

open System.Threading

let WIDTH = 4096
let HEIGHT = 4096
let MAX_ITER = 256
let NUM_THREADS = 16

[<Struct>]
type WorkerOut =
    val mutable Inside: uint64
    val mutable Iters: uint64
    val mutable Hash: uint64

let runWorker (tid: int) (img: byte[]) (outs: WorkerOut[]) =
    let rowBytes = WIDTH >>> 3
    let invW = 2.0 / float WIDTH
    let invH = 2.0 / float HEIGHT
    let mutable inside = 0UL
    let mutable totalIters = 0UL
    let mutable xorHash = 0UL

    let mutable y = tid
    while y < HEIGHT do
        let ci = float y * invH - 1.0
        let rowOff = y * rowBytes
        let mutable byteAcc = 0uy
        let mutable rh = 14695981039346656037UL ^^^ (uint64 (y + 1) * 0x9E3779B97F4A7C15UL)
        for x = 0 to WIDTH - 1 do
            let cr = float x * invW - 1.5
            let mutable zr = 0.0
            let mutable zi = 0.0
            let mutable iter = 0
            let mutable escaped = false
            while not escaped && iter < MAX_ITER do
                let zr2 = zr * zr
                let zi2 = zi * zi
                if zr2 + zi2 > 4.0 then
                    escaped <- true
                else
                    zi <- 2.0 * zr * zi + ci
                    zr <- zr2 - zi2 + cr
                    iter <- iter + 1
            totalIters <- totalIters + uint64 iter
            byteAcc <- byteAcc <<< 1
            if iter = MAX_ITER then
                byteAcc <- byteAcc ||| 1uy
                inside <- inside + 1UL
            if (x &&& 7) = 7 then
                img.[rowOff + (x >>> 3)] <- byteAcc
                rh <- (rh ^^^ uint64 byteAcc) * 1099511628211UL
                byteAcc <- 0uy
        xorHash <- xorHash ^^^ rh
        y <- y + NUM_THREADS

    outs.[tid].Inside <- inside
    outs.[tid].Iters <- totalIters
    outs.[tid].Hash <- xorHash

[<EntryPoint>]
let main _ =
    let rowBytes = WIDTH >>> 3
    let img = Array.zeroCreate<byte> (rowBytes * HEIGHT)
    let outs = Array.zeroCreate<WorkerOut> NUM_THREADS
    let threads = Array.zeroCreate<Thread> NUM_THREADS

    for t = 0 to NUM_THREADS - 1 do
        let tid = t
        let th = Thread(fun () -> runWorker tid img outs)
        threads.[t] <- th
        th.Start()

    for t = 0 to NUM_THREADS - 1 do
        threads.[t].Join()

    let mutable inside = 0UL
    let mutable iters = 0UL
    let mutable hash = 0UL
    for t = 0 to NUM_THREADS - 1 do
        inside <- inside + outs.[t].Inside
        iters <- iters + outs.[t].Iters
        hash <- hash ^^^ outs.[t].Hash

    printfn "RESULT=%u:%u:%u" inside iters hash
    0
