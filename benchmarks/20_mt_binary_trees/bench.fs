module Bench

open System
open System.Threading

let MIN_DEPTH = 4
let MAX_DEPTH = 16
let ROUNDS = 2
let NUM_THREADS = 16

[<AllowNullLiteral; Sealed>]
type Node(left: Node, right: Node) =
    member _.Left = left
    member _.Right = right

let rec makeTree (depth: int) : Node =
    if depth > 0 then
        Node(makeTree (depth - 1), makeTree (depth - 1))
    else
        Node(null, null)

let rec checkTree (n: Node) : int64 =
    if isNull n.Left then
        1L
    else
        1L + checkTree n.Left + checkTree n.Right

let runWorker (tid: int) (res: int64[]) =
    let mutable sum = 0L
    for _ = 1 to ROUNDS do
        let mutable depth = MIN_DEPTH
        while depth <= MAX_DEPTH do
            let iters = (1 <<< (MAX_DEPTH - depth + MIN_DEPTH)) / NUM_THREADS
            for _ = 1 to iters do
                sum <- sum + checkTree (makeTree depth)
            depth <- depth + 2
    res.[tid] <- sum

[<EntryPoint>]
let main _ =
    let stretchDepth = MAX_DEPTH + 1
    let stretchCheck = checkTree (makeTree stretchDepth)
    let longLived = makeTree MAX_DEPTH

    let res = Array.zeroCreate<int64> NUM_THREADS
    let threads = Array.zeroCreate<Thread> NUM_THREADS
    for t = 0 to NUM_THREADS - 1 do
        let tid = t
        let th = Thread(fun () -> runWorker tid res)
        threads.[t] <- th
        th.Start()

    for t = 0 to NUM_THREADS - 1 do
        threads.[t].Join()

    let mutable totalCheck = 0L
    for t = 0 to NUM_THREADS - 1 do
        totalCheck <- totalCheck + res.[t]

    let longCheck = checkTree longLived
    GC.KeepAlive(longLived)

    printfn "RESULT=%d:%d:%d" stretchCheck totalCheck longCheck
    0
