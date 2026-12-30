import std/typedthreads

const
  Width = 4096
  Height = 4096
  MaxIter = 256
  Threads = 16

type
  WorkerArgs = object
    tid: int
    img: ptr UncheckedArray[uint8]
    inside: uint64
    iters: uint64
    hash: uint64

proc worker(w: ptr WorkerArgs) {.thread.} =
  const
    rowBytes = Width shr 3
    invW = 2.0 / float64(Width)
    invH = 2.0 / float64(Height)
  var inside = 0'u64
  var totalIters = 0'u64
  var xorHash = 0'u64

  var y = w.tid
  while y < Height:
    let ci = float64(y) * invH - 1.0
    let rowOff = y * rowBytes
    var byteAcc = 0'u8
    var rh = 14695981039346656037'u64 xor (uint64(y + 1) * 0x9E3779B97F4A7C15'u64)
    for x in 0 ..< Width:
      let cr = float64(x) * invW - 1.5
      var zr = 0.0
      var zi = 0.0
      var iter = 0
      while iter < MaxIter:
        let zr2 = zr * zr
        let zi2 = zi * zi
        if zr2 + zi2 > 4.0:
          break
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        inc iter
      totalIters += uint64(iter)
      byteAcc = byteAcc shl 1
      if iter == MaxIter:
        byteAcc = byteAcc or 1'u8
        inc inside
      if (x and 7) == 7:
        w.img[rowOff + (x shr 3)] = byteAcc
        rh = (rh xor uint64(byteAcc)) * 1099511628211'u64
        byteAcc = 0'u8
    xorHash = xorHash xor rh
    y += Threads

  w.inside = inside
  w.iters = totalIters
  w.hash = xorHash

proc main() =
  const total = (Width shr 3) * Height
  let img = cast[ptr UncheckedArray[uint8]](allocShared(total))

  var th: array[Threads, Thread[ptr WorkerArgs]]
  var args: array[Threads, WorkerArgs]
  for i in 0 ..< Threads:
    args[i] = WorkerArgs(tid: i, img: img, inside: 0'u64, iters: 0'u64, hash: 0'u64)
    createThread(th[i], worker, addr args[i])

  var inside = 0'u64
  var iters = 0'u64
  var hash = 0'u64
  for i in 0 ..< Threads:
    joinThread(th[i])
    inside += args[i].inside
    iters += args[i].iters
    hash = hash xor args[i].hash

  deallocShared(img)
  echo "RESULT=", inside, ":", iters, ":", hash

main()
