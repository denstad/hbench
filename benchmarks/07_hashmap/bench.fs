module Bench

let inline mix64 (x: uint64) =
    let mutable v = x + 0x9E3779B97F4A7C15UL
    v <- (v ^^^ (v >>> 30)) * 0xBF58476D1CE4E5B9UL
    v <- (v ^^^ (v >>> 27)) * 0x94D049BB133111EBUL
    v ^^^ (v >>> 31)

[<Sealed>]
type HashMap(initCap: int) =
    let mutable keys = Array.zeroCreate<uint64> initCap
    let mutable vals = Array.zeroCreate<uint64> initCap
    let mutable states = Array.zeroCreate<byte> initCap
    let mutable cap = initCap
    let mutable count = 0
    let mutable used = 0

    let alloc (newCap: int) =
        keys <- Array.zeroCreate<uint64> newCap
        vals <- Array.zeroCreate<uint64> newCap
        states <- Array.zeroCreate<byte> newCap
        cap <- newCap
        count <- 0
        used <- 0

    member _.Count = count

    member this.Rehash(newCap: int) =
        let ok = keys
        let ov = vals
        let os = states
        let ocap = cap
        alloc newCap
        for i = 0 to ocap - 1 do
            if os.[i] = 1uy then
                this.Put(ok.[i], ov.[i])

    member this.Put(key: uint64, value: uint64) =
        if int64 (used + 1) * 10L >= int64 cap * 7L then
            let nextCap = if count * 2 < cap then cap else cap * 2
            this.Rehash(nextCap)
        let mask = cap - 1
        let mutable idx = int (mix64 key &&& uint64 mask)
        let mutable firstTomb = -1
        let mutable searching = true
        while searching do
            let st = states.[idx]
            if st = 0uy then
                let target = if firstTomb <> -1 then firstTomb else idx
                if firstTomb = -1 then
                    used <- used + 1
                keys.[target] <- key
                vals.[target] <- value
                states.[target] <- 1uy
                count <- count + 1
                searching <- false
            elif st = 1uy && keys.[idx] = key then
                vals.[idx] <- value
                searching <- false
            else
                if st = 2uy && firstTomb = -1 then
                    firstTomb <- idx
                idx <- (idx + 1) &&& mask

    member _.Get(key: uint64, outVal: byref<uint64>) =
        let mask = cap - 1
        let mutable idx = int (mix64 key &&& uint64 mask)
        let mutable found = false
        let mutable searching = true
        while searching do
            let st = states.[idx]
            if st = 0uy then
                outVal <- 0UL
                searching <- false
            elif st = 1uy && keys.[idx] = key then
                outVal <- vals.[idx]
                found <- true
                searching <- false
            else
                idx <- (idx + 1) &&& mask
        found

    member _.Del(key: uint64) =
        let mask = cap - 1
        let mutable idx = int (mix64 key &&& uint64 mask)
        let mutable deleted = false
        let mutable searching = true
        while searching do
            let st = states.[idx]
            if st = 0uy then
                searching <- false
            elif st = 1uy && keys.[idx] = key then
                states.[idx] <- 2uy
                count <- count - 1
                deleted <- true
                searching <- false
            else
                idx <- (idx + 1) &&& mask
        deleted

[<EntryPoint>]
let main _ =
    let m = HashMap(16)

    for i = 0 to 1499999 do
        let iu = uint64 i
        m.Put(mix64 (iu + 1UL), iu * 3UL + 7UL)
    for i = 0 to 499999 do
        m.Del(mix64 (uint64 i + 1UL)) |> ignore
    for i = 1500000 to 1999999 do
        let iu = uint64 i
        m.Put(mix64 (iu + 1UL), iu * 3UL + 7UL)

    let mutable found = 0UL
    let mutable vsum = 0UL
    let mutable v = 0UL
    for i = 0 to 1999999 do
        if m.Get(mix64 (uint64 i + 1UL), &v) then
            found <- found + 1UL
            vsum <- vsum + v

    printfn "RESULT=%u:%u:%u" (uint64 m.Count) found vsum
    0
