import std/typedthreads

const
  MinDepth = 4
  MaxDepth = 16
  Rounds = 2
  Threads = 16

type
  Node = object
    left: ptr Node
    right: ptr Node

  WorkerArgs = object
    sum: int64

proc makeTree(depth: int): ptr Node =
  let n = createSharedU(Node)
  if depth > 0:
    n.left = makeTree(depth - 1)
    n.right = makeTree(depth - 1)
  else:
    n.left = nil
    n.right = nil
  n

proc checkTree(n: ptr Node): int64 =
  if n.left == nil:
    return 1
  1 + checkTree(n.left) + checkTree(n.right)

proc freeTree(n: ptr Node) =
  if n == nil:
    return
  if n.left != nil:
    freeTree(n.left)
    freeTree(n.right)
  deallocShared(n)

proc worker(w: ptr WorkerArgs) {.thread.} =
  var sum = 0'i64
  for r in 0 ..< Rounds:
    var depth = MinDepth
    while depth <= MaxDepth:
      let iters = (1 shl (MaxDepth - depth + MinDepth)) div Threads
      for i in 0 ..< iters:
        let t = makeTree(depth)
        sum += checkTree(t)
        freeTree(t)
      depth += 2
  w.sum = sum

proc main() =
  const stretchDepth = MaxDepth + 1
  let stretch = makeTree(stretchDepth)
  let stretchCheck = checkTree(stretch)
  freeTree(stretch)

  let longLived = makeTree(MaxDepth)

  var th: array[Threads, Thread[ptr WorkerArgs]]
  var args: array[Threads, WorkerArgs]
  for t in 0 ..< Threads:
    args[t] = WorkerArgs(sum: 0'i64)
    createThread(th[t], worker, addr args[t])

  var totalCheck = 0'i64
  for t in 0 ..< Threads:
    joinThread(th[t])
    totalCheck += args[t].sum

  let longCheck = checkTree(longLived)
  freeTree(longLived)

  echo "RESULT=", stretchCheck, ":", totalCheck, ":", longCheck

main()
