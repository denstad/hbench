proc runMandelbrot(w, h, maxIter: int): tuple[inside, hash: uint64] =
  let rowBytes = w shr 3
  var img = newSeq[uint8](rowBytes * h)

  var inside = 0'u64
  let invW = 2.0 / float64(w)
  let invH = 2.0 / float64(h)

  for y in 0 ..< h:
    let ci = float64(y) * invH - 1.0
    let rowOff = y * rowBytes
    var byteAcc = 0'u8
    for x in 0 ..< w:
      let cr = float64(x) * invW - 1.5
      var zr = 0.0
      var zi = 0.0
      var iter = 0
      while iter < maxIter:
        let zr2 = zr * zr
        let zi2 = zi * zi
        if zr2 + zi2 > 4.0:
          break
        zi = 2.0 * zr * zi + ci
        zr = zr2 - zi2 + cr
        inc iter
      byteAcc = byteAcc shl 1
      if iter == maxIter:
        byteAcc = byteAcc or 1'u8
        inc inside
      if (x and 7) == 7:
        img[rowOff + (x shr 3)] = byteAcc
        byteAcc = 0'u8

  var hash = 14695981039346656037'u64
  for i in 0 ..< img.len:
    hash = (hash xor uint64(img[i])) * 1099511628211'u64

  (inside, hash)

proc main() =
  let (inside, hash) = runMandelbrot(2048, 2048, 256)
  echo "RESULT=", inside, ":", hash

main()
