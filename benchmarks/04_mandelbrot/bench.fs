module Bench

let runMandelbrot (w: int) (h: int) (maxIter: int) =
    let rowBytes = w >>> 3
    let total = rowBytes * h
    let img = Array.zeroCreate<byte> total

    let mutable inside = 0UL
    let invW = 2.0 / float w
    let invH = 2.0 / float h

    for y = 0 to h - 1 do
        let ci = float y * invH - 1.0
        let rowOff = y * rowBytes
        let mutable byteAcc = 0uy
        for x = 0 to w - 1 do
            let cr = float x * invW - 1.5
            let mutable zr = 0.0
            let mutable zi = 0.0
            let mutable iter = 0
            while iter < maxIter do
                let zr2 = zr * zr
                let zi2 = zi * zi
                if zr2 + zi2 > 4.0 then
                    iter <- maxIter + 1
                else
                    zi <- 2.0 * zr * zi + ci
                    zr <- zr2 - zi2 + cr
                    iter <- iter + 1
            byteAcc <- byteAcc <<< 1
            if iter = maxIter then
                byteAcc <- byteAcc ||| 1uy
                inside <- inside + 1UL
            if (x &&& 7) = 7 then
                img.[rowOff + (x >>> 3)] <- byteAcc
                byteAcc <- 0uy

    let mutable hash = 14695981039346656037UL
    for i = 0 to total - 1 do
        hash <- (hash ^^^ uint64 img.[i]) * 1099511628211UL

    struct (inside, hash)

[<EntryPoint>]
let main _ =
    let struct (inside, hash) = runMandelbrot 2048 2048 256
    printfn "RESULT=%u:%u" inside hash
    0
