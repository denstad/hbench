module Bench

open System
open System.Globalization
open System.Numerics
open System.Text
open System.Threading

let IV: uint32[] =
    [|
        0x6A09E667u; 0xBB67AE85u; 0x3C6EF372u; 0xA54FF53Au
        0x510E527Fu; 0x9B05688Cu; 0x1F83D9ABu; 0x5BE0CD19u
    |]

let MSG_PERM: int[] = [| 2; 6; 3; 10; 7; 0; 4; 13; 1; 11; 12; 5; 9; 14; 15; 8 |]

let FLAG_CHUNK_START = 1u
let FLAG_CHUNK_END = 2u
let FLAG_PARENT = 4u
let FLAG_ROOT = 8u

let NUM_THREADS = 16
let CHUNK_BYTES = 4 * 1024 * 1024
let NUM_TASKS = 64

let inline rotr32 (x: uint32) (n: int) = BitOperations.RotateRight(x, n)

let inline loadU32Le (p: byte[]) (off: int) =
    uint32 p.[off]
    ||| (uint32 p.[off + 1] <<< 8)
    ||| (uint32 p.[off + 2] <<< 16)
    ||| (uint32 p.[off + 3] <<< 24)

let inline gFn (st: uint32[]) (a: int) (b: int) (c: int) (d: int) (mx: uint32) (my: uint32) =
    st.[a] <- st.[a] + st.[b] + mx
    st.[d] <- rotr32 (st.[d] ^^^ st.[a]) 16
    st.[c] <- st.[c] + st.[d]
    st.[b] <- rotr32 (st.[b] ^^^ st.[c]) 12
    st.[a] <- st.[a] + st.[b] + my
    st.[d] <- rotr32 (st.[d] ^^^ st.[a]) 8
    st.[c] <- st.[c] + st.[d]
    st.[b] <- rotr32 (st.[b] ^^^ st.[c]) 7

let blake3Compress
    (st: uint32[])
    (m: uint32[])
    (tmp: uint32[])
    (cv: uint32[])
    (blockWords: uint32[])
    (counter: uint64)
    (blockLen: uint32)
    (flags: uint32)
    (outWords: uint32[])
    =
    for i = 0 to 7 do
        st.[i] <- cv.[i]
    st.[8] <- IV.[0]
    st.[9] <- IV.[1]
    st.[10] <- IV.[2]
    st.[11] <- IV.[3]
    st.[12] <- uint32 counter
    st.[13] <- uint32 (counter >>> 32)
    st.[14] <- blockLen
    st.[15] <- flags
    for i = 0 to 15 do
        m.[i] <- blockWords.[i]

    let perm = MSG_PERM
    for r = 0 to 6 do
        gFn st 0 4 8 12 m.[0] m.[1]
        gFn st 1 5 9 13 m.[2] m.[3]
        gFn st 2 6 10 14 m.[4] m.[5]
        gFn st 3 7 11 15 m.[6] m.[7]
        gFn st 0 5 10 15 m.[8] m.[9]
        gFn st 1 6 11 12 m.[10] m.[11]
        gFn st 2 7 8 13 m.[12] m.[13]
        gFn st 3 4 9 14 m.[14] m.[15]
        if r < 6 then
            for i = 0 to 15 do
                tmp.[i] <- m.[perm.[i]]
            for i = 0 to 15 do
                m.[i] <- tmp.[i]

    for i = 0 to 7 do
        outWords.[i] <- st.[i] ^^^ st.[i + 8]
        outWords.[i + 8] <- st.[i + 8] ^^^ cv.[i]

let hashChunk1024
    (st: uint32[])
    (m: uint32[])
    (tmp: uint32[])
    (cv: uint32[])
    (words: uint32[])
    (outWords: uint32[])
    (buf: byte[])
    (chunkOff: int)
    (chunkCounter: uint64)
    (outCv: uint32[])
    =
    for i = 0 to 7 do
        cv.[i] <- IV.[i]
    for b = 0 to 15 do
        let bp = chunkOff + b * 64
        for i = 0 to 15 do
            words.[i] <- loadU32Le buf (bp + i * 4)
        let mutable fl = 0u
        if b = 0 then
            fl <- fl ||| FLAG_CHUNK_START
        if b = 15 then
            fl <- fl ||| FLAG_CHUNK_END
        blake3Compress st m tmp cv words chunkCounter 64u fl outWords
        for i = 0 to 7 do
            cv.[i] <- outWords.[i]
    for i = 0 to 7 do
        outCv.[i] <- cv.[i]

let runWorker (tid: int) (buf: byte[]) (digests: byte[]) =
    let cvStack = Array.zeroCreate<uint32> (32 * 8)
    let st = Array.zeroCreate<uint32> 16
    let m = Array.zeroCreate<uint32> 16
    let tmp = Array.zeroCreate<uint32> 16
    let cv = Array.zeroCreate<uint32> 8
    let newCv = Array.zeroCreate<uint32> 8
    let words = Array.zeroCreate<uint32> 16
    let outWords = Array.zeroCreate<uint32> 16

    let mutable taskId = tid
    while taskId < NUM_TASKS do
        let mutable stackLen = 0
        let mutable localChunks = 0UL
        let baseCounter = uint64 taskId * 4096UL

        let mutable off = 0
        while off < CHUNK_BYTES do
            hashChunk1024 st m tmp cv words outWords buf off (baseCounter + localChunks) newCv
            localChunks <- localChunks + 1UL
            let mutable totalChunks = localChunks
            while (totalChunks &&& 1UL) = 0UL do
                stackLen <- stackLen - 1
                let stackOff = stackLen * 8
                for i = 0 to 7 do
                    words.[i] <- cvStack.[stackOff + i]
                for i = 0 to 7 do
                    words.[8 + i] <- newCv.[i]
                let mutable fl = FLAG_PARENT
                if totalChunks = 4096UL && stackLen = 0 then
                    fl <- fl ||| FLAG_ROOT
                blake3Compress st m tmp IV words 0UL 64u fl outWords
                for i = 0 to 7 do
                    newCv.[i] <- outWords.[i]
                totalChunks <- totalChunks >>> 1
            let pushOff = stackLen * 8
            for i = 0 to 7 do
                cvStack.[pushOff + i] <- newCv.[i]
            stackLen <- stackLen + 1
            off <- off + 1024

        let dstOff = taskId * 32
        for i = 0 to 7 do
            let w = cvStack.[i]
            digests.[dstOff + i * 4 + 0] <- byte (w &&& 0xFFu)
            digests.[dstOff + i * 4 + 1] <- byte ((w >>> 8) &&& 0xFFu)
            digests.[dstOff + i * 4 + 2] <- byte ((w >>> 16) &&& 0xFFu)
            digests.[dstOff + i * 4 + 3] <- byte ((w >>> 24) &&& 0xFFu)

        taskId <- taskId + NUM_THREADS

[<EntryPoint>]
let main _ =
    let buf = Array.zeroCreate<byte> CHUNK_BYTES
    for i = 0 to CHUNK_BYTES - 1 do
        buf.[i] <- byte (((i * 31 + 17) ^^^ (i >>> 7)) &&& 0xFF)

    let digests = Array.zeroCreate<byte> (NUM_TASKS * 32)
    let threads = Array.zeroCreate<Thread> NUM_THREADS
    for t = 0 to NUM_THREADS - 1 do
        let tid = t
        let th = Thread(fun () -> runWorker tid buf digests)
        threads.[t] <- th
        th.Start()

    for t = 0 to NUM_THREADS - 1 do
        threads.[t].Join()

    let xorD = Array.zeroCreate<byte> 32
    let mutable fnv = 14695981039346656037UL
    for t = 0 to NUM_TASKS - 1 do
        let baseOff = t * 32
        for k = 0 to 31 do
            let b = digests.[baseOff + k]
            xorD.[k] <- xorD.[k] ^^^ b
            fnv <- (fnv ^^^ uint64 b) * 1099511628211UL

    let sb = StringBuilder(7 + 64 + 1 + 20)
    sb.Append("RESULT=") |> ignore
    for k = 0 to 31 do
        sb.Append(xorD.[k].ToString("x2")) |> ignore
    sb.Append(':') |> ignore
    sb.Append(fnv.ToString(CultureInfo.InvariantCulture)) |> ignore
    Console.WriteLine(sb.ToString())
    0
