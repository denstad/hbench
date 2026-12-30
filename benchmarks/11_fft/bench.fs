module Bench

open System

let FFT_N = 262144
let FFT_PASSES = 12
let PI = 3.14159265358979323846

let fftInplace (re: float[]) (im: float[]) (n: int) =
    let mutable j = 0
    for i = 1 to n - 1 do
        let mutable bit = n >>> 1
        while (j &&& bit) <> 0 do
            j <- j ^^^ bit
            bit <- bit >>> 1
        j <- j ^^^ bit
        if i < j then
            let tr = re.[i]
            re.[i] <- re.[j]
            re.[j] <- tr
            let ti = im.[i]
            im.[i] <- im.[j]
            im.[j] <- ti

    let mutable len = 2
    while len <= n do
        let half = len >>> 1
        let ang = -2.0 * PI / float len
        let wlenR = Math.Cos(ang)
        let wlenI = Math.Sin(ang)
        let mutable i = 0
        while i < n do
            let mutable wr = 1.0
            let mutable wi = 0.0
            for k = 0 to half - 1 do
                let u = i + k
                let v = u + half
                let vr = re.[v] * wr - im.[v] * wi
                let vi = re.[v] * wi + im.[v] * wr
                let ur = re.[u]
                let ui = im.[u]
                re.[u] <- ur + vr
                im.[u] <- ui + vi
                re.[v] <- ur - vr
                im.[v] <- ui - vi
                let nwr = wr * wlenR - wi * wlenI
                let nwi = wr * wlenI + wi * wlenR
                wr <- nwr
                wi <- nwi
            i <- i + len
        len <- len <<< 1

[<EntryPoint>]
let main _ =
    let re = Array.zeroCreate<float> FFT_N
    let im = Array.zeroCreate<float> FFT_N

    let mutable sumR = 0.0
    let mutable sumI = 0.0
    for p = 0 to FFT_PASSES - 1 do
        for i = 0 to FFT_N - 1 do
            let v1 = (i * 73 + p * 31 + 19) &&& 1023
            let v2 = (i * 19 + p * 97 + 7) &&& 1023
            re.[i] <- (float v1 - 512.0) / 512.0
            im.[i] <- (float v2 - 512.0) / 1024.0
        fftInplace re im FFT_N
        let mutable i = 0
        while i < FFT_N do
            sumR <- sumR + re.[i]
            sumI <- sumI + im.[i]
            i <- i + 17

    let qr = int64 (sumR * 100.0 + (if sumR < 0.0 then -0.5 else 0.5))
    let qi = int64 (sumI * 100.0 + (if sumI < 0.0 then -0.5 else 0.5))
    printfn "RESULT=%d:%d" qr qi
    0
