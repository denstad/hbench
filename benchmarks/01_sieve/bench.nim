proc runSieve(limit: int): tuple[count, xsum: uint64] =
  let maxK = (limit - 1) shr 1
  let nbytes = (maxK shr 3) + 1
  var bits = newSeq[uint8](nbytes)

  var k = 1
  while true:
    let p = (k shl 1) + 1
    if p * p > limit:
      break
    if ((bits[k shr 3] shr (k and 7)) and 1'u8) == 0'u8:
      var j = (p * p - 1) shr 1
      while j <= maxK:
        bits[j shr 3] = bits[j shr 3] or (1'u8 shl (j and 7))
        j += p
    inc k

  var count = 1'u64
  var xsum = 2'u64
  for i in 1 .. maxK:
    if ((bits[i shr 3] shr (i and 7)) and 1'u8) == 0'u8:
      inc count
      xsum = xsum xor uint64((i shl 1) + 1)

  (count, xsum)

proc main() =
  let (count, xsum) = runSieve(100_000_000)
  echo "RESULT=", count, ":", xsum

main()
