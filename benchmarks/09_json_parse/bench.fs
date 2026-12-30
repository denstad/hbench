module Bench

open System
open System.Text

[<Sealed>]
type Parser(buf: byte[], len: int) =
    let mutable pos = 0
    let mutable objCount = 0L
    let mutable strBytes = 0L
    let mutable intSum = 0L
    let mutable decSum = 0L
    let mutable trueCount = 0L

    let skipWs () =
        let mutable cont = true
        while cont && pos < len do
            let c = buf.[pos]
            if c = 32uy || c = 10uy || c = 13uy || c = 9uy then
                pos <- pos + 1
            else
                cont <- false

    let parseString () =
        pos <- pos + 1
        let mutable cont = true
        while cont && pos < len do
            let c = buf.[pos]
            pos <- pos + 1
            if c = 34uy then
                cont <- false
            elif c = 92uy && pos < len then
                pos <- pos + 1
                strBytes <- strBytes + 1L
            else
                strBytes <- strBytes + 1L

    let parseNumber () =
        let mutable sign = 1L
        if pos < len && buf.[pos] = 45uy then
            sign <- -1L
            pos <- pos + 1
        let mutable iv = 0L
        let mutable readingInt = true
        while readingInt && pos < len do
            let c = buf.[pos]
            if c >= 48uy && c <= 57uy then
                iv <- iv * 10L + int64 (c - 48uy)
                pos <- pos + 1
            else
                readingInt <- false
        if pos < len && buf.[pos] = 46uy then
            pos <- pos + 1
            let mutable frac = 0L
            let mutable digits = 0
            let mutable readingFrac = true
            while readingFrac && pos < len do
                let c = buf.[pos]
                if c >= 48uy && c <= 57uy then
                    if digits < 2 then
                        frac <- frac * 10L + int64 (c - 48uy)
                        digits <- digits + 1
                    pos <- pos + 1
                else
                    readingFrac <- false
            while digits < 2 do
                frac <- frac * 10L
                digits <- digits + 1
            decSum <- decSum + sign * (iv * 100L + frac)
        else
            intSum <- intSum + sign * iv

    let rec parseObject () =
        objCount <- objCount + 1L
        pos <- pos + 1
        skipWs ()
        if pos < len && buf.[pos] = 125uy then
            pos <- pos + 1
        else
            let mutable cont = true
            while cont && pos < len do
                skipWs ()
                parseString ()
                skipWs ()
                if pos < len && buf.[pos] = 58uy then
                    pos <- pos + 1
                parseValue ()
                skipWs ()
                if pos < len && buf.[pos] = 44uy then
                    pos <- pos + 1
                elif pos < len && buf.[pos] = 125uy then
                    pos <- pos + 1
                    cont <- false
                else
                    cont <- false

    and parseArray () =
        pos <- pos + 1
        skipWs ()
        if pos < len && buf.[pos] = 93uy then
            pos <- pos + 1
        else
            let mutable cont = true
            while cont && pos < len do
                parseValue ()
                skipWs ()
                if pos < len && buf.[pos] = 44uy then
                    pos <- pos + 1
                elif pos < len && buf.[pos] = 93uy then
                    pos <- pos + 1
                    cont <- false
                else
                    cont <- false

    and parseValue () =
        skipWs ()
        if pos < len then
            let c = buf.[pos]
            if c = 123uy then
                parseObject ()
            elif c = 91uy then
                parseArray ()
            elif c = 34uy then
                parseString ()
            elif c = 116uy then
                trueCount <- trueCount + 1L
                pos <- pos + 4
            elif c = 102uy then
                pos <- pos + 5
            elif c = 110uy then
                pos <- pos + 4
            else
                parseNumber ()

    member _.Parse() = parseValue ()
    member _.ObjCount = objCount
    member _.StrBytes = strBytes
    member _.IntSum = intSum
    member _.DecSum = decSum
    member _.TrueCount = trueCount

let inline appendBytes (dst: byte[]) (pos: int) (src: byte[]) =
    Buffer.BlockCopy(src, 0, dst, pos, src.Length)
    pos + src.Length

let appendI64 (dst: byte[]) (tmp: byte[]) (pos0: int) (v0: int64) =
    let mutable pos = pos0
    let mutable v = v0
    if v < 0L then
        dst.[pos] <- 45uy
        pos <- pos + 1
        v <- -v
    let mutable n = 0
    if v = 0L then
        tmp.[0] <- 48uy
        n <- 1
    else
        while v > 0L do
            tmp.[n] <- byte (48L + (v % 10L))
            n <- n + 1
            v <- v / 10L
    while n > 0 do
        n <- n - 1
        dst.[pos] <- tmp.[n]
        pos <- pos + 1
    pos

[<EntryPoint>]
let main _ =
    let count = 100000
    let cap = count * 128 + 64
    let buf = Array.zeroCreate<byte> cap
    let tmp = Array.zeroCreate<byte> 32

    let sId = Encoding.ASCII.GetBytes("{\"id\":")
    let sTrue = Encoding.ASCII.GetBytes(",\"active\":true,\"score\":")
    let sFalse = Encoding.ASCII.GetBytes(",\"active\":false,\"score\":")
    let sAlpha = Encoding.ASCII.GetBytes(",\"tags\":[\"alpha\",")
    let sGamma = Encoding.ASCII.GetBytes(",\"tags\":[\"gamma\",")
    let sBeta = Encoding.ASCII.GetBytes("\"beta\"],\"meta\":{\"x\":")
    let sDelta = Encoding.ASCII.GetBytes("\"delta\"],\"meta\":{\"x\":")
    let sY = Encoding.ASCII.GetBytes(",\"y\":")
    let sEnd = Encoding.ASCII.GetBytes("}}")

    let mutable pos = 0
    buf.[pos] <- 91uy
    pos <- pos + 1
    for i0 = 0 to count - 1 do
        let i = int64 i0
        if i > 0L then
            buf.[pos] <- 44uy
            pos <- pos + 1
        pos <- appendBytes buf pos sId
        pos <- appendI64 buf tmp pos i
        pos <- appendBytes buf pos (if i % 3L <> 0L then sTrue else sFalse)
        pos <- appendI64 buf tmp pos ((i * 17L) % 1000L)
        buf.[pos] <- 46uy
        pos <- pos + 1
        let frac = (i * 31L) % 100L
        if frac < 10L then
            buf.[pos] <- 48uy
            pos <- pos + 1
        pos <- appendI64 buf tmp pos frac
        pos <- appendBytes buf pos (if (i &&& 1L) = 0L then sAlpha else sGamma)
        pos <- appendBytes buf pos (if (i &&& 2L) = 0L then sBeta else sDelta)
        pos <- appendI64 buf tmp pos ((i * 13L) % 500L)
        pos <- appendBytes buf pos sY
        pos <- appendI64 buf tmp pos (-((i * 7L) % 500L))
        pos <- appendBytes buf pos sEnd
    buf.[pos] <- 93uy
    pos <- pos + 1

    let p = Parser(buf, pos)
    p.Parse()

    printfn "RESULT=%d:%d:%d:%d:%d" p.ObjCount p.StrBytes p.IntSum p.DecSum p.TrueCount
    0
