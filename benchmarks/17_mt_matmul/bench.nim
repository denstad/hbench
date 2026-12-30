import std/typedthreads

const
  MatN = 1024
  Threads = 16

type
  WorkerArgs = object
    r0: int
    r1: int
    a: ptr UncheckedArray[float64]
    b: ptr UncheckedArray[float64]
    c: ptr UncheckedArray[float64]

proc worker(w: ptr WorkerArgs) {.thread.} =
  const n = MatN
  for i in w.r0 ..< w.r1:
    let ci = i * n
    for j in 0 ..< n:
      w.c[ci + j] = 0.0
    for k in 0 ..< n:
      let aik = w.a[ci + k]
      let bk = k * n
      for j in 0 ..< n:
        w.c[ci + j] += aik * w.b[bk + j]

proc main() =
  const
    n = MatN
    nn = n * n
  let a = cast[ptr UncheckedArray[float64]](allocShared(nn * sizeof(float64)))
  let b = cast[ptr UncheckedArray[float64]](allocShared(nn * sizeof(float64)))
  let c = cast[ptr UncheckedArray[float64]](allocShared(nn * sizeof(float64)))

  for i in 0 ..< n:
    let row = i * n
    for j in 0 ..< n:
      a[row + j] = (float64((i * 131 + j * 17) mod 1024) - 512.0) / 512.0
      b[row + j] = (float64((i * 37 + j * 97) mod 1024) - 512.0) / 512.0

  var th: array[Threads, Thread[ptr WorkerArgs]]
  var args: array[Threads, WorkerArgs]
  const rowsPer = n div Threads
  for t in 0 ..< Threads:
    args[t] = WorkerArgs(r0: t * rowsPer, r1: (t + 1) * rowsPer, a: a, b: b, c: c)
    createThread(th[t], worker, addr args[t])
  for t in 0 ..< Threads:
    joinThread(th[t])

  var trace = 0.0
  for i in 0 ..< n:
    trace += c[i * n + i]
  var sample = 0.0
  var idx = 0
  while idx < nn:
    sample += c[idx]
    idx += 7

  deallocShared(a)
  deallocShared(b)
  deallocShared(c)

  let tr = int64(trace * 1_000_000.0 + (if trace < 0.0: -0.5 else: 0.5))
  let sp = int64(sample * 1_000_000.0 + (if sample < 0.0: -0.5 else: 0.5))
  echo "RESULT=", tr, ":", sp

main()
