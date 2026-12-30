module Bench

let runSieve (limit: int) =
    let maxK = (limit - 1) >>> 1
    let nbytes = (maxK >>> 3) + 1
    let bits = Array.zeroCreate<byte> nbytes

    let mutable k = 1
    let mutable doneLoop = false
    while not doneLoop do
        let p = (k <<< 1) + 1
        if int64 p * int64 p > int64 limit then
            doneLoop <- true
        else
            if ((int bits.[k >>> 3] >>> (k &&& 7)) &&& 1) = 0 then
                let mutable j = (p * p - 1) >>> 1
                while j <= maxK do
                    let idx = j >>> 3
                    bits.[idx] <- bits.[idx] ||| byte (1 <<< (j &&& 7))
                    j <- j + p
            k <- k + 1

    let mutable count = 1UL
    let mutable xsum = 2UL
    for i = 1 to maxK do
        if ((int bits.[i >>> 3] >>> (i &&& 7)) &&& 1) = 0 then
            count <- count + 1UL
            xsum <- xsum ^^^ uint64 ((i <<< 1) + 1)

    struct (count, xsum)

[<EntryPoint>]
let main _ =
    let struct (count, xsum) = runSieve 100000000
    printfn "RESULT=%u:%u" count xsum
    0
