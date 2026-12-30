const
  NumNodes = 200_000
  Deg = 6
  NumEdges = NumNodes * Deg
  InfDist = 0x3fffffffffffffff'u64

proc splitmix64(state: var uint64): uint64 {.inline.} =
  state += 0x9e3779b97f4a7c15'u64
  var z = state
  z = (z xor (z shr 30)) * 0xbf58476d1ce4e5b9'u64
  z = (z xor (z shr 27)) * 0x94d049bb133111eb'u64
  z xor (z shr 31)

type
  HeapItem = object
    dist: uint64
    node: uint32

proc heapPush(h: var seq[HeapItem], hlen: var int, dist: uint64, node: uint32) {.inline.} =
  if hlen == h.len:
    let ncap = if h.len == 0: 1024 else: h.len * 2
    h.setLen(ncap)
  var i = hlen
  inc hlen
  while i > 0:
    let p = (i - 1) shr 1
    if h[p].dist <= dist:
      break
    h[i] = h[p]
    i = p
  h[i] = HeapItem(dist: dist, node: node)

proc heapPop(h: var seq[HeapItem], hlen: var int): HeapItem {.inline.} =
  result = h[0]
  dec hlen
  let n = hlen
  if n > 0:
    let last = h[n]
    var i = 0
    while true:
      let l = (i shl 1) + 1
      if l >= n:
        break
      let r = l + 1
      let c = if r < n and h[r].dist < h[l].dist: r else: l
      if last.dist <= h[c].dist:
        break
      h[i] = h[c]
      i = c
    h[i] = last

proc main() =
  var to = newSeqUninit[uint32](NumEdges)
  var wt = newSeqUninit[uint32](NumEdges)
  var dist = newSeqUninit[uint64](NumNodes)

  var rng = 0x123456789abcdef0'u64
  for u in 0 ..< NumNodes:
    let base = u * Deg
    to[base] = if u + 1 < NumNodes: uint32(u + 1) else: 0'u32
    wt[base] = uint32((splitmix64(rng) mod 997'u64) + 1'u64)
    for k in 1 ..< Deg:
      let r1 = splitmix64(rng)
      let r2 = splitmix64(rng)
      to[base + k] = uint32(r1 mod uint64(NumNodes))
      wt[base + k] = uint32((r2 mod 997'u64) + 1'u64)

  var heap: seq[HeapItem] = @[]
  var checksum = 0'u64
  var maxDist = 0'u64

  for src in 0'u32 ..< 3'u32:
    for i in 0 ..< NumNodes:
      dist[i] = InfDist
    var hlen = 0
    dist[int(src)] = 0'u64
    heapPush(heap, hlen, 0'u64, src)

    while hlen > 0:
      let cur = heapPop(heap, hlen)
      if cur.dist > dist[int(cur.node)]:
        continue
      let base = int(cur.node) * Deg
      for k in 0 ..< Deg:
        let v = to[base + k]
        let nd = cur.dist + uint64(wt[base + k])
        if nd < dist[int(v)]:
          dist[int(v)] = nd
          heapPush(heap, hlen, nd, v)

    for i in 0 ..< NumNodes:
      checksum += dist[i]
      if dist[i] > maxDist:
        maxDist = dist[i]

  echo "RESULT=", checksum, " ", maxDist

main()
