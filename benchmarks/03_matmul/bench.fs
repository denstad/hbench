module Bench

open System

let runMatmul (n: int) =
    let nn = n * n
    let a = Array.zeroCreate<float> nn
    let b = Array.zeroCreate<float> nn
    let c = Array.zeroCreate<float> nn

    for i = 0 to n - 1 do
        let row = i * n
        for j = 0 to n - 1 do
            a.[row + j] <- (float ((i * 131 + j * 17) % 1024) - 512.0) / 512.0
            b.[row + j] <- (float ((i * 37 + j * 97) % 1024) - 512.0) / 512.0

    for i = 0 to n - 1 do
        let ci = c.AsSpan(i * n, n)
        let aiOff = i * n
        for k = 0 to n - 1 do
            let aik = a.[aiOff + k]
            let bk = b.AsSpan(k * n, n)
            for j = 0 to n - 1 do
                ci.[j] <- ci.[j] + aik * bk.[j]

    let mutable trace = 0.0
    for i = 0 to n - 1 do
        trace <- trace + c.[i * n + i]

    let mutable sample = 0.0
    let mutable idx = 0
    while idx < nn do
        sample <- sample + c.[idx]
        idx <- idx + 7

    let outTrace = int64 (trace * 1000000.0 + (if trace < 0.0 then -0.5 else 0.5))
    let outSample = int64 (sample * 1000000.0 + (if sample < 0.0 then -0.5 else 0.5))
    struct (outTrace, outSample)

[<EntryPoint>]
let main _ =
    let struct (tr, sp) = runMatmul 512
    printfn "RESULT=%d:%d" tr sp
    0
