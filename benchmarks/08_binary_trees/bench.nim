type
  Node = object
    left: ptr Node
    right: ptr Node

proc makeTree(depth: int): ptr Node =
  let n = createU(Node)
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
  dealloc(n)

proc main() =
  const
    minDepth = 4
    maxDepth = 16
    stretchDepth = maxDepth + 1

  let stretch = makeTree(stretchDepth)
  let stretchCheck = checkTree(stretch)
  freeTree(stretch)

  let longLived = makeTree(maxDepth)

  var totalCheck = 0'i64
  var depth = minDepth
  while depth <= maxDepth:
    let iterations = 1 shl (maxDepth - depth + minDepth)
    var check = 0'i64
    for i in 0 ..< iterations:
      let t = makeTree(depth)
      check += checkTree(t)
      freeTree(t)
    totalCheck += check
    depth += 2

  let longCheck = checkTree(longLived)
  freeTree(longLived)

  echo "RESULT=", stretchCheck, ":", totalCheck, ":", longCheck

main()
