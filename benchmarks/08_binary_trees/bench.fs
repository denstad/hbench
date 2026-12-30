module Bench

open System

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

[<EntryPoint>]
let main _ =
    let minDepth = 4
    let maxDepth = 16
    let stretchDepth = maxDepth + 1

    let stretchCheck = checkTree (makeTree stretchDepth)
    let longLived = makeTree maxDepth

    let mutable totalCheck = 0L
    let mutable depth = minDepth
    while depth <= maxDepth do
        let iterations = 1 <<< (maxDepth - depth + minDepth)
        let mutable check = 0L
        for _ = 1 to iterations do
            check <- check + checkTree (makeTree depth)
        totalCheck <- totalCheck + check
        depth <- depth + 2

    let longCheck = checkTree longLived
    GC.KeepAlive(longLived)

    printfn "RESULT=%d:%d:%d" stretchCheck totalCheck longCheck
    0
