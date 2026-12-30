proc insertionSort(a: var seq[uint64], lo, hi: int) {.inline.} =
  for i in (lo + 1) .. hi:
    let key = a[i]
    var j = i
    while j > lo and a[j - 1] > key:
      a[j] = a[j - 1]
      dec j
    a[j] = key

proc quicksort(a: var seq[uint64], n: int) =
  if n <= 1:
    return
  var stackLo: array[128, int]
  var stackHi: array[128, int]
  var sp = 0
  stackLo[sp] = 0
  stackHi[sp] = n - 1
  inc sp

  while sp > 0:
    dec sp
    var lo = stackLo[sp]
    var hi = stackHi[sp]

    while hi > lo:
      if hi - lo <= 16:
        insertionSort(a, lo, hi)
        break
      let mid = lo + ((hi - lo) shr 1)
      if a[mid] < a[lo]: swap(a[lo], a[mid])
      if a[hi] < a[lo]: swap(a[lo], a[hi])
      if a[hi] < a[mid]: swap(a[mid], a[hi])
      let pivot = a[mid]

      var i = lo
      var j = hi
      while true:
        while a[i] < pivot: inc i
        while a[j] > pivot: dec j
        if i >= j:
          break
        swap(a[i], a[j])
        inc i
        dec j

      if j - lo < hi - (j + 1):
        if j + 1 < hi:
          stackLo[sp] = j + 1
          stackHi[sp] = hi
          inc sp
        hi = j
      else:
        if lo < j:
          stackLo[sp] = lo
          stackHi[sp] = j
          inc sp
        lo = j + 1

proc main() =
  const n = 2_000_000
  var a = newSeqUninit[uint64](n)

  var s = 0x123456789ABCDEF0'u64
  for i in 0 ..< n:
    s += 0x9E3779B97F4A7C15'u64
    var z = s
    z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9'u64
    z = (z xor (z shr 27)) * 0x94D049BB133111EB'u64
    a[i] = z xor (z shr 31)

  quicksort(a, n)

  var ok = 1
  for i in 1 ..< n:
    if a[i - 1] > a[i]:
      ok = 0
      break

  echo "RESULT=", ok, ":", a[0], ":", a[n shr 1], ":", a[n - 1]

main()
