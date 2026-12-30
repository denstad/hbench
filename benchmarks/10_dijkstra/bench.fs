module Bench

open System

let NUM_NODES = 200000
let DEG = 6
let NUM_EDGES = NUM_NODES * DEG
let INF_DIST = 0x3fffffffffffffffUL

let inline splitMix64 (state: byref<uint64>) =
    state <- state + 0x9e3779b97f4a7c15UL
    let mutable z = state
    z <- (z ^^^ (z >>> 30)) * 0xbf58476d1ce4e5b9UL
    z <- (z ^^^ (z >>> 27)) * 0x94d049bb133111ebUL
    z ^^^ (z >>> 31)

[<Struct>]
type HeapItem =
    val Dist: uint64
    val Node: uint32
    new(dist, node) = { Dist = dist; Node = node }

let heapPush (buf: byref<HeapItem[]>) (len: byref<int>) (dist: uint64) (node: uint32) =
    if len = buf.Length then
        let ncap = if buf.Length = 0 then 1024 else buf.Length * 2
        Array.Resize(&buf, ncap)
    let mutable i = len
    len <- len + 1
    let h = buf
    let mutable sifting = true
    while i > 0 && sifting do
        let p = (i - 1) >>> 1
        if h.[p].Dist <= dist then
            sifting <- false
        else
            h.[i] <- h.[p]
            i <- p
    h.[i] <- HeapItem(dist, node)

let heapPop (h: HeapItem[]) (len: byref<int>) =
    let top = h.[0]
    let n = len - 1
    len <- n
    if n > 0 then
        let last = h.[n]
        let mutable i = 0
        let mutable sifting = true
        while sifting do
            let l = (i <<< 1) + 1
            if l >= n then
                sifting <- false
            else
                let r = l + 1
                let c = if r < n && h.[r].Dist < h.[l].Dist then r else l
                if last.Dist <= h.[c].Dist then
                    sifting <- false
                else
                    h.[i] <- h.[c]
                    i <- c
        h.[i] <- last
    top

[<EntryPoint>]
let main _ =
    let toArr = Array.zeroCreate<uint32> NUM_EDGES
    let wtArr = Array.zeroCreate<uint32> NUM_EDGES
    let dist = Array.zeroCreate<uint64> NUM_NODES

    let mutable rng = 0x123456789abcdef0UL
    for u = 0 to NUM_NODES - 1 do
        let b = u * DEG
        toArr.[b] <- if u + 1 < NUM_NODES then uint32 (u + 1) else 0u
        wtArr.[b] <- uint32 ((splitMix64 &rng % 997UL) + 1UL)
        for k = 1 to DEG - 1 do
            let r1 = splitMix64 &rng
            let r2 = splitMix64 &rng
            toArr.[b + k] <- uint32 (r1 % uint64 NUM_NODES)
            wtArr.[b + k] <- uint32 ((r2 % 997UL) + 1UL)

    let mutable heap = Array.empty<HeapItem>
    let mutable checksum = 0UL
    let mutable maxDist = 0UL

    for src = 0 to 2 do
        Array.Fill(dist, INF_DIST)
        let mutable hlen = 0
        dist.[src] <- 0UL
        heapPush &heap &hlen 0UL (uint32 src)

        while hlen > 0 do
            let cur = heapPop heap &hlen
            if cur.Dist <= dist.[int cur.Node] then
                let b = int cur.Node * DEG
                for k = 0 to DEG - 1 do
                    let v = int toArr.[b + k]
                    let nd = cur.Dist + uint64 wtArr.[b + k]
                    if nd < dist.[v] then
                        dist.[v] <- nd
                        heapPush &heap &hlen nd (uint32 v)

        for i = 0 to NUM_NODES - 1 do
            checksum <- checksum + dist.[i]
            if dist.[i] > maxDist then
                maxDist <- dist.[i]

    printfn "RESULT=%u %u" checksum maxDist
    0
