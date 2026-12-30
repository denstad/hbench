module Bench

let insertionSort (a: uint64[]) (lo: int) (hi: int) =
    for i = lo + 1 to hi do
        let key = a.[i]
        let mutable j = i
        while j > lo && a.[j - 1] > key do
            a.[j] <- a.[j - 1]
            j <- j - 1
        a.[j] <- key

let quicksort (a: uint64[]) (n: int) =
    if n > 1 then
        let stackLo = Array.zeroCreate<int> 128
        let stackHi = Array.zeroCreate<int> 128
        let mutable sp = 0
        stackLo.[sp] <- 0
        stackHi.[sp] <- n - 1
        sp <- sp + 1

        while sp > 0 do
            sp <- sp - 1
            let mutable lo = stackLo.[sp]
            let mutable hi = stackHi.[sp]

            while hi > lo do
                if hi - lo <= 16 then
                    insertionSort a lo hi
                    lo <- hi
                else
                    let mid = lo + ((hi - lo) >>> 1)
                    if a.[mid] < a.[lo] then
                        let t = a.[lo]
                        a.[lo] <- a.[mid]
                        a.[mid] <- t
                    if a.[hi] < a.[lo] then
                        let t = a.[lo]
                        a.[lo] <- a.[hi]
                        a.[hi] <- t
                    if a.[hi] < a.[mid] then
                        let t = a.[mid]
                        a.[mid] <- a.[hi]
                        a.[hi] <- t
                    let pivot = a.[mid]

                    let mutable i = lo
                    let mutable j = hi
                    let mutable partitioning = true
                    while partitioning do
                        while a.[i] < pivot do
                            i <- i + 1
                        while a.[j] > pivot do
                            j <- j - 1
                        if i >= j then
                            partitioning <- false
                        else
                            let t = a.[i]
                            a.[i] <- a.[j]
                            a.[j] <- t
                            i <- i + 1
                            j <- j - 1

                    if j - lo < hi - (j + 1) then
                        if j + 1 < hi then
                            stackLo.[sp] <- j + 1
                            stackHi.[sp] <- hi
                            sp <- sp + 1
                        hi <- j
                    else
                        if lo < j then
                            stackLo.[sp] <- lo
                            stackHi.[sp] <- j
                            sp <- sp + 1
                        lo <- j + 1

[<EntryPoint>]
let main _ =
    let n = 2000000
    let a = Array.zeroCreate<uint64> n

    let mutable s = 0x123456789ABCDEF0UL
    for i = 0 to n - 1 do
        s <- s + 0x9E3779B97F4A7C15UL
        let mutable z = s
        z <- (z ^^^ (z >>> 30)) * 0xBF58476D1CE4E5B9UL
        z <- (z ^^^ (z >>> 27)) * 0x94D049BB133111EBUL
        a.[i] <- z ^^^ (z >>> 31)

    quicksort a n

    let mutable ok = 1
    let mutable i = 1
    while i < n do
        if a.[i - 1] > a.[i] then
            ok <- 0
            i <- n
        else
            i <- i + 1

    printfn "RESULT=%d:%u:%u:%u" ok a.[0] a.[n >>> 1] a.[n - 1]
    0
