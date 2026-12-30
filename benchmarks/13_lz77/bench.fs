module Bench

open System
open System.Text

let CORPUS_LEN = 16 * 1024 * 1024
let HASH_SIZE = 65536
let MAX_DIST = 32767
let MAX_MATCH = 131

let inline loadU32Le (p: byte[]) (off: int) =
    uint32 p.[off]
    ||| (uint32 p.[off + 1] <<< 8)
    ||| (uint32 p.[off + 2] <<< 16)
    ||| (uint32 p.[off + 3] <<< 24)

let inline hash4 (v: uint32) = (v * 2654435761u) >>> 16

let lz77Compress (src: byte[]) (n: int) (dst: byte[]) =
    let ht = Array.create HASH_SIZE 0xFFFFFFFFu
    let mutable ip = 0
    let mutable op = 0
    let mutable litStart = 0

    while ip + 4 <= n do
        let h = int (hash4 (loadU32Le src ip))
        let cand = ht.[h]
        ht.[h] <- uint32 ip

        let mutable bestLen = 0
        let mutable bestDist = 0
        if cand <> 0xFFFFFFFFu && ip > int cand && (ip - int cand) <= MAX_DIST then
            let candIdx = int cand
            let dist = ip - candIdx
            let mutable maxL = n - ip
            if maxL > MAX_MATCH then
                maxL <- MAX_MATCH
            let mutable mlen = 0
            while mlen < maxL && src.[candIdx + mlen] = src.[ip + mlen] do
                mlen <- mlen + 1
            if mlen >= 4 then
                bestLen <- mlen
                bestDist <- dist

        if bestLen >= 4 then
            while litStart < ip do
                let mutable chunk = ip - litStart
                if chunk > 128 then
                    chunk <- 128
                dst.[op] <- byte (chunk - 1)
                op <- op + 1
                Buffer.BlockCopy(src, litStart, dst, op, chunk)
                op <- op + chunk
                litStart <- litStart + chunk

            dst.[op] <- byte (128 + (bestLen - 4))
            dst.[op + 1] <- byte (bestDist &&& 0xFF)
            dst.[op + 2] <- byte ((bestDist >>> 8) &&& 0xFF)
            op <- op + 3

            let nextIp = ip + bestLen
            let mutable cur = ip + 1
            while cur < nextIp && cur + 4 <= n do
                ht.[int (hash4 (loadU32Le src cur))] <- uint32 cur
                cur <- cur + 1
            ip <- nextIp
            litStart <- ip
        else
            ip <- ip + 1

    while litStart < n do
        let mutable chunk = n - litStart
        if chunk > 128 then
            chunk <- 128
        dst.[op] <- byte (chunk - 1)
        op <- op + 1
        Buffer.BlockCopy(src, litStart, dst, op, chunk)
        op <- op + chunk
        litStart <- litStart + chunk

    op

let lz77Decompress (src: byte[]) (compLen: int) (dst: byte[]) =
    let mutable ip = 0
    let mutable op = 0
    while ip < compLen do
        let tag = int src.[ip]
        ip <- ip + 1
        if tag < 128 then
            let len = tag + 1
            Buffer.BlockCopy(src, ip, dst, op, len)
            ip <- ip + len
            op <- op + len
        else
            let len = (tag - 128) + 4
            let dist = int src.[ip] ||| (int src.[ip + 1] <<< 8)
            ip <- ip + 2
            let matchPos = op - dist
            for k = 0 to len - 1 do
                dst.[op + k] <- dst.[matchPos + k]
            op <- op + len
    op

[<EntryPoint>]
let main _ =
    let src = Array.zeroCreate<byte> CORPUS_LEN
    let comp = Array.zeroCreate<byte> (CORPUS_LEN + CORPUS_LEN / 32 + 64)
    let dec = Array.zeroCreate<byte> CORPUS_LEN

    let phrase =
        Encoding.ASCII.GetBytes(
            "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
        )
    let plen = phrase.Length
    let mutable rng = 0x123456789ABCDEF0UL
    let mutable pos = 0

    while pos < CORPUS_LEN do
        rng <- rng + 0x9E3779B97F4A7C15UL
        let mutable z = rng
        z <- (z ^^^ (z >>> 30)) * 0xBF58476D1CE4E5B9UL
        z <- (z ^^^ (z >>> 27)) * 0x94D049BB133111EBUL
        z <- z ^^^ (z >>> 31)
        if (z &&& 3UL) <> 0UL then
            let mutable take = CORPUS_LEN - pos
            if take > plen then
                take <- plen
            Buffer.BlockCopy(phrase, 0, src, pos, take)
            if take > 12 then
                src.[pos + 11] <- byte (48UL + ((z >>> 4) &&& 7UL))
            pos <- pos + take
        else
            let mutable run = 8 + int ((z >>> 8) &&& 15UL)
            if run > CORPUS_LEN - pos then
                run <- CORPUS_LEN - pos
            for k = 0 to run - 1 do
                src.[pos + k] <- byte (((z >>> ((k &&& 7) * 8)) ^^^ uint64 (pos + k)) &&& 0xFFUL)
            pos <- pos + run

    let compLen = lz77Compress src CORPUS_LEN comp
    let decLen = lz77Decompress comp compLen dec
    if decLen <> CORPUS_LEN || not (src.AsSpan().SequenceEqual(dec.AsSpan())) then
        invalidOp "LZ77 round-trip verification failed"

    let mutable h = 14695981039346656037UL
    for i = 0 to CORPUS_LEN - 1 do
        h <- (h ^^^ uint64 dec.[i]) * 1099511628211UL

    printfn "RESULT=%d:%u" compLen h
    0
