module Bench

open System.Text

let OP_CHAR = 0uy
let OP_RANGE = 1uy
let OP_ANY = 2uy
let OP_SPLIT = 3uy
let OP_JMP = 4uy
let OP_MATCH = 5uy

[<Struct>]
type Inst =
    val Op: byte
    val C1: byte
    val C2: byte
    val X: uint16
    val Y: uint16
    new(op, c1, c2, x, y) = { Op = op; C1 = c1; C2 = c2; X = x; Y = y }

let PROG: Inst[] =
    [|
        Inst(OP_SPLIT, 0uy, 0uy, 3us, 1us)
        Inst(OP_ANY, 0uy, 0uy, 0us, 0us)
        Inst(OP_JMP, 0uy, 0uy, 0us, 0us)
        Inst(OP_SPLIT, 0uy, 0uy, 4us, 8us)
        Inst(OP_CHAR, byte 'e', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'r', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'r', 0uy, 0us, 0us)
        Inst(OP_JMP, 0uy, 0uy, 12us, 0us)
        Inst(OP_CHAR, byte 'w', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'a', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'r', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'n', 0uy, 0us, 0us)
        Inst(OP_RANGE, byte '0', byte '9', 0us, 0us)
        Inst(OP_SPLIT, 0uy, 0uy, 12us, 14us)
        Inst(OP_CHAR, byte ':', 0uy, 0us, 0us)
        Inst(OP_RANGE, byte 'a', byte 'z', 0us, 0us)
        Inst(OP_SPLIT, 0uy, 0uy, 15us, 17us)
        Inst(OP_SPLIT, 0uy, 0uy, 18us, 21us)
        Inst(OP_CHAR, byte 'd', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'x', 0uy, 0us, 0us)
        Inst(OP_JMP, 0uy, 0uy, 23us, 0us)
        Inst(OP_CHAR, byte 'v', 0uy, 0us, 0us)
        Inst(OP_CHAR, byte 'k', 0uy, 0us, 0us)
        Inst(OP_SPLIT, 0uy, 0uy, 24us, 26us)
        Inst(OP_RANGE, byte '0', byte '9', 0us, 0us)
        Inst(OP_JMP, 0uy, 0uy, 27us, 0us)
        Inst(OP_RANGE, byte 'a', byte 'f', 0us, 0us)
        Inst(OP_SPLIT, 0uy, 0uy, 23us, 28us)
        Inst(OP_MATCH, 0uy, 0uy, 0us, 0us)
    |]

let NUM_STATES = 29
let NUM_LINES = 400000
let LINE_LEN = 64

let inline addState
    (stack: uint16[])
    (list: uint16[])
    (len: byref<int>)
    (visited: uint32[])
    (gen: uint32)
    (pc: uint16)
    =
    let prog = PROG
    let mutable sp = 0
    stack.[sp] <- pc
    sp <- sp + 1
    while sp > 0 do
        sp <- sp - 1
        let s = int stack.[sp]
        if visited.[s] <> gen then
            visited.[s] <- gen
            let inst = prog.[s]
            if inst.Op = OP_SPLIT then
                stack.[sp] <- inst.Y
                stack.[sp + 1] <- inst.X
                sp <- sp + 2
            elif inst.Op = OP_JMP then
                stack.[sp] <- inst.X
                sp <- sp + 1
            else
                list.[len] <- uint16 s
                len <- len + 1

let nfaMatch
    (line: byte[])
    (visited: uint32[])
    (stack: uint16[])
    (cur: uint16[])
    (nxt: uint16[])
    (genIo: byref<uint32>)
    =
    let prog = PROG
    let mutable curLen = 0
    genIo <- genIo + 1u
    let mutable gen = genIo
    addState stack cur &curLen visited gen 0us

    let mutable matched = false
    let mutable failed = false
    let mutable i = 0
    while not matched && not failed && i < LINE_LEN do
        let ch = line.[i]
        let mutable nxtLen = 0
        genIo <- genIo + 1u
        gen <- genIo
        let mutable k = 0
        while not matched && k < curLen do
            let s = int cur.[k]
            let inst = prog.[s]
            if inst.Op = OP_MATCH then
                matched <- true
            elif inst.Op = OP_CHAR then
                if ch = inst.C1 then
                    addState stack nxt &nxtLen visited gen (uint16 (s + 1))
            elif inst.Op = OP_RANGE then
                if ch >= inst.C1 && ch <= inst.C2 then
                    addState stack nxt &nxtLen visited gen (uint16 (s + 1))
            elif inst.Op = OP_ANY then
                addState stack nxt &nxtLen visited gen (uint16 (s + 1))
            k <- k + 1
        if not matched then
            curLen <- nxtLen
            for m = 0 to curLen - 1 do
                cur.[m] <- nxt.[m]
            if curLen = 0 then
                failed <- true
        i <- i + 1

    if matched then
        true
    elif failed then
        false
    else
        let mutable found = false
        let mutable k = 0
        while not found && k < curLen do
            if prog.[int cur.[k]].Op = OP_MATCH then
                found <- true
            k <- k + 1
        found

let inline splitMix64 (st: byref<uint64>) =
    st <- st + 0x9E3779B97F4A7C15UL
    let mutable z = st
    z <- (z ^^^ (z >>> 30)) * 0xBF58476D1CE4E5B9UL
    z <- (z ^^^ (z >>> 27)) * 0x94D049BB133111EBUL
    z ^^^ (z >>> 31)

[<EntryPoint>]
let main _ =
    let line = Array.zeroCreate<byte> LINE_LEN
    let visited = Array.zeroCreate<uint32> NUM_STATES
    let stack = Array.zeroCreate<uint16> 64
    let cur = Array.zeroCreate<uint16> NUM_STATES
    let nxt = Array.zeroCreate<uint16> NUM_STATES
    let mutable gen = 0u
    let mutable rng = 0xCAFEBABE12345678UL
    let mutable matches = 0UL
    let mutable checksum = 14695981039346656037UL

    let hex = Encoding.ASCII.GetBytes("0123456789abcdef")

    for idx = 0 to NUM_LINES - 1 do
        let r0 = splitMix64 &rng
        let r1 = splitMix64 &rng
        for i = 0 to LINE_LEN - 1 do
            line.[i] <- byte (97UL + ((r0 + uint64 (i * 7) + uint64 idx) % 26UL))

        let mutable pos = int (r0 &&& 31UL)
        let kind = uint32 ((r0 >>> 8) &&& 7UL)
        if kind < 5u then
            if (kind &&& 1u) = 0u then
                line.[pos] <- byte 'e'
                line.[pos + 1] <- byte 'r'
                line.[pos + 2] <- byte 'r'
                pos <- pos + 3
            else
                line.[pos] <- byte 'w'
                line.[pos + 1] <- byte 'a'
                line.[pos + 2] <- byte 'r'
                line.[pos + 3] <- byte 'n'
                pos <- pos + 4
            line.[pos] <- byte (48UL + (r1 % 10UL))
            line.[pos + 1] <- byte (48UL + ((r1 >>> 4) % 10UL))
            line.[pos + 2] <- if kind = 4u then byte '_' else byte ':'
            line.[pos + 3] <- byte 's'
            line.[pos + 4] <- byte 'h'
            line.[pos + 5] <- byte 'd'
            pos <- pos + 6
            if (r1 &&& 3UL) = 0UL then
                line.[pos] <- byte 'd'
                line.[pos + 1] <- byte 'x'
            elif (r1 &&& 3UL) = 1UL then
                line.[pos] <- byte 'v'
                line.[pos + 1] <- byte 'k'
            else
                line.[pos] <- byte 'g'
                line.[pos + 1] <- byte 'l'
            line.[pos + 2] <- hex.[int ((r1 >>> 8) &&& 15UL)]
            line.[pos + 3] <- hex.[int ((r1 >>> 12) &&& 15UL)]

        if nfaMatch line visited stack cur nxt &gen then
            matches <- matches + 1UL
            checksum <- (checksum ^^^ uint64 idx) * 1099511628211UL

    printfn "RESULT=%u:%u" matches checksum
    0
