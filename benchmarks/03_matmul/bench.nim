proc runMatmul(n: int): tuple[tr, sp: int64] =
  let nn = n * n
  var a = newSeqUninit[float64](nn)
  var b = newSeqUninit[float64](nn)
  var c = newSeq[float64](nn)

  for i in 0 ..< n:
    let row = i * n
    for j in 0 ..< n:
      a[row + j] = (float64((i * 131 + j * 17) mod 1024) - 512.0) / 512.0
      b[row + j] = (float64((i * 37 + j * 97) mod 1024) - 512.0) / 512.0

  for i in 0 ..< n:
    let ci = i * n
    for k in 0 ..< n:
      let aik = a[ci + k]
      let bk = k * n
      for j in 0 ..< n:
        c[ci + j] += aik * b[bk + j]

  var trace = 0.0
  for i in 0 ..< n:
    trace += c[i * n + i]

  var sample = 0.0
  var idx = 0
  while idx < nn:
    sample += c[idx]
    idx += 7

  let tr = int64(trace * 1_000_000.0 + (if trace < 0.0: -0.5 else: 0.5))
  let sp = int64(sample * 1_000_000.0 + (if sample < 0.0: -0.5 else: 0.5))
  (tr, sp)

proc main() =
  let (tr, sp) = runMatmul(512)
  echo "RESULT=", tr, ":", sp

main()
