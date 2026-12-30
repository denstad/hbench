module Bench

open System
open System.Numerics
open System.Text

let K: uint32[] =
    [|
        0x428a2f98u; 0x71374491u; 0xb5c0fbcfu; 0xe9b5dba5u; 0x3956c25bu; 0x59f111f1u; 0x923f82a4u; 0xab1c5ed5u
        0xd807aa98u; 0x12835b01u; 0x243185beu; 0x550c7dc3u; 0x72be5d74u; 0x80deb1feu; 0x9bdc06a7u; 0xc19bf174u
        0xe49b69c1u; 0xefbe4786u; 0x0fc19dc6u; 0x240ca1ccu; 0x2de92c6fu; 0x4a7484aau; 0x5cb0a9dcu; 0x76f988dau
        0x983e5152u; 0xa831c66du; 0xb00327c8u; 0xbf597fc7u; 0xc6e00bf3u; 0xd5a79147u; 0x06ca6351u; 0x14292967u
        0x27b70a85u; 0x2e1b2138u; 0x4d2c6dfcu; 0x53380d13u; 0x650a7354u; 0x766a0abbu; 0x81c2c92eu; 0x92722c85u
        0xa2bfe8a1u; 0xa81a664bu; 0xc24b8b70u; 0xc76c51a3u; 0xd192e819u; 0xd6990624u; 0xf40e3585u; 0x106aa070u
        0x19a4c116u; 0x1e376c08u; 0x2748774cu; 0x34b0bcb5u; 0x391c0cb3u; 0x4ed8aa4au; 0x5b9cca4fu; 0x682e6ff3u
        0x748f82eeu; 0x78a5636fu; 0x84c87814u; 0x8cc70208u; 0x90befffau; 0xa4506cebu; 0xbef9a3f7u; 0xc67178f2u
    |]

let inline rotr32 (x: uint32) (n: int) = BitOperations.RotateRight(x, n)

[<Sealed>]
type Sha256() =
    let h = Array.zeroCreate<uint32> 8
    let buf = Array.zeroCreate<byte> 64
    let w = Array.zeroCreate<uint32> 64
    let mutable bufLen = 0
    let mutable totalLen = 0UL

    let compress (blk: byte[]) (blkOff: int) =
        for i = 0 to 15 do
            let o = blkOff + i * 4
            w.[i] <-
                (uint32 blk.[o] <<< 24)
                ||| (uint32 blk.[o + 1] <<< 16)
                ||| (uint32 blk.[o + 2] <<< 8)
                ||| uint32 blk.[o + 3]

        for i = 16 to 63 do
            let w15 = w.[i - 15]
            let w2 = w.[i - 2]
            let s0 = rotr32 w15 7 ^^^ rotr32 w15 18 ^^^ (w15 >>> 3)
            let s1 = rotr32 w2 17 ^^^ rotr32 w2 19 ^^^ (w2 >>> 10)
            w.[i] <- w.[i - 16] + s0 + w.[i - 7] + s1

        let mutable a = h.[0]
        let mutable b = h.[1]
        let mutable c = h.[2]
        let mutable d = h.[3]
        let mutable e = h.[4]
        let mutable f = h.[5]
        let mutable g = h.[6]
        let mutable hh = h.[7]
        let k = K

        for i = 0 to 63 do
            let s1 = rotr32 e 6 ^^^ rotr32 e 11 ^^^ rotr32 e 25
            let ch = (e &&& f) ^^^ ((~~~e) &&& g)
            let t1 = hh + s1 + ch + k.[i] + w.[i]
            let s0 = rotr32 a 2 ^^^ rotr32 a 13 ^^^ rotr32 a 22
            let maj = (a &&& b) ^^^ (a &&& c) ^^^ (b &&& c)
            let t2 = s0 + maj
            hh <- g
            g <- f
            f <- e
            e <- d + t1
            d <- c
            c <- b
            b <- a
            a <- t1 + t2

        h.[0] <- h.[0] + a
        h.[1] <- h.[1] + b
        h.[2] <- h.[2] + c
        h.[3] <- h.[3] + d
        h.[4] <- h.[4] + e
        h.[5] <- h.[5] + f
        h.[6] <- h.[6] + g
        h.[7] <- h.[7] + hh

    member _.Init() =
        h.[0] <- 0x6a09e667u
        h.[1] <- 0xbb67ae85u
        h.[2] <- 0x3c6ef372u
        h.[3] <- 0xa54ff53au
        h.[4] <- 0x510e527fu
        h.[5] <- 0x9b05688cu
        h.[6] <- 0x1f83d9abu
        h.[7] <- 0x5be0cd19u
        bufLen <- 0
        totalLen <- 0UL

    member _.Update(data: byte[]) =
        let len = data.Length
        totalLen <- totalLen + uint64 len
        let mutable off = 0
        if bufLen > 0 then
            let need = 64 - bufLen
            let take = if len < need then len else need
            Buffer.BlockCopy(data, 0, buf, bufLen, take)
            bufLen <- bufLen + take
            off <- off + take
            if bufLen = 64 then
                compress buf 0
                bufLen <- 0
        while off + 64 <= len do
            compress data off
            off <- off + 64
        if off < len then
            let rem = len - off
            Buffer.BlockCopy(data, off, buf, bufLen, rem)
            bufLen <- bufLen + rem

    member _.Finish(digest: byte[]) =
        let bits = totalLen * 8UL
        buf.[bufLen] <- 0x80uy
        bufLen <- bufLen + 1
        if bufLen > 56 then
            while bufLen < 64 do
                buf.[bufLen] <- 0uy
                bufLen <- bufLen + 1
            compress buf 0
            bufLen <- 0
        while bufLen < 56 do
            buf.[bufLen] <- 0uy
            bufLen <- bufLen + 1
        for i = 0 to 7 do
            buf.[56 + i] <- byte ((bits >>> (56 - i * 8)) &&& 0xFFUL)
        compress buf 0
        for i = 0 to 7 do
            let v = h.[i]
            digest.[i * 4] <- byte (v >>> 24)
            digest.[i * 4 + 1] <- byte (v >>> 16)
            digest.[i * 4 + 2] <- byte (v >>> 8)
            digest.[i * 4 + 3] <- byte v

[<EntryPoint>]
let main _ =
    let chunkLen = 1048576
    let chunk = Array.zeroCreate<byte> chunkLen
    for i = 0 to chunkLen - 1 do
        chunk.[i] <- byte (((i * 31 + 17) ^^^ (i >>> 7)) &&& 0xFF)

    let st = Sha256()
    st.Init()
    for _ = 0 to 127 do
        st.Update(chunk)
    let digest = Array.zeroCreate<byte> 32
    st.Finish(digest)

    let sb = StringBuilder(7 + 64)
    sb.Append("RESULT=") |> ignore
    for i = 0 to 31 do
        sb.Append(digest.[i].ToString("x2")) |> ignore
    Console.WriteLine(sb.ToString())
    0
