module Bench

open System
open System.Threading

let MAT_N = 1024
let NUM_THREADS = 16

let worker (r0: int) (r1: int) (a: float[]) (b: float[]) (c: float[]) =
    let n = MAT_N
    for i = r0 to r1 - 1 do
        let rowI = i * n
        let ci = c.AsSpan(rowI, n)
        for k = 0 to n - 1 do
            let aik = a.[rowI + k]
            let bk = b.AsSpan(k * n, n)
            for j = 0 to n - 1 do
                ci.[j] <- ci.[j] + aik * bk.[j]

[<EntryPoint>]
let main _ =
    let n = MAT_N
    let nn = n * n
    let a = Array.zeroCreate<float> nn
    let b = Array.zeroCreate<float> nn
    let c = Array.zeroCreate<float> nn

    for i = 0 to n - 1 do
        let row = i * n
        for j = 0 to n - 1 do
            a.[row + j] <- (float ((i * 131 + j * 17) % 1024) - 512.0) / 512.0
            b.[row + j] <- (float ((i * 37 + j * 97) % 1024) - 512.0) / 512.0

    let threads = Array.zeroCreate<Thread> NUM_THREADS
    let rowsPer = n / NUM_THREADS
    for t = 0 to NUM_THREADS - 1 do
        let r0 = t * rowsPer
        let r1 = r0 + rowsPer
        let th = Thread(fun () -> worker r0 r1 a b c)
        threads.[t] <- th
        th.Start()

    for t = 0 to NUM_THREADS - 1 do
        threads.[t].Join()

    let mutable trace = 0.0
    for i = 0 to n - 1 do
        trace <- trace + c.[i * n + i]

    let mutable sample = 0.0
    let mutable idx = 0
    while idx < nn do
        sample <- sample + c.[idx]
        idx <- idx + 7

    let tr = int64 (trace * 1000000.0 + (if trace < 0.0 then -0.5 else 0.5))
    let sp = int64 (sample * 1000000.0 + (if sample < 0.0 then -0.5 else 0.5))
    printfn "RESULT=%d:%d" tr sp
    0
