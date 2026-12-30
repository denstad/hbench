import std/math

const
  FftN = 262144
  FftPasses = 12
  PiVal = 3.14159265358979323846

proc fftInplace(re, im: var seq[float64], n: int) =
  var j = 0
  for i in 1 ..< n:
    var bit = n shr 1
    while (j and bit) != 0:
      j = j xor bit
      bit = bit shr 1
    j = j xor bit
    if i < j:
      swap(re[i], re[j])
      swap(im[i], im[j])

  var length = 2
  while length <= n:
    let half = length shr 1
    let ang = -2.0 * PiVal / float64(length)
    let wlenR = cos(ang)
    let wlenI = sin(ang)
    var i = 0
    while i < n:
      var wr = 1.0
      var wi = 0.0
      for k in 0 ..< half:
        let u = i + k
        let v = u + half
        let vr = re[v] * wr - im[v] * wi
        let vi = re[v] * wi + im[v] * wr
        let ur = re[u]
        let ui = im[u]
        re[u] = ur + vr
        im[u] = ui + vi
        re[v] = ur - vr
        im[v] = ui - vi
        let nwr = wr * wlenR - wi * wlenI
        let nwi = wr * wlenI + wi * wlenR
        wr = nwr
        wi = nwi
      i += length
    length = length shl 1

proc main() =
  var re = newSeqUninit[float64](FftN)
  var im = newSeqUninit[float64](FftN)

  var sumR = 0.0
  var sumI = 0.0
  for p in 0 ..< FftPasses:
    for i in 0 ..< FftN:
      let v1 = (i * 73 + p * 31 + 19) and 1023
      let v2 = (i * 19 + p * 97 + 7) and 1023
      re[i] = (float64(v1) - 512.0) / 512.0
      im[i] = (float64(v2) - 512.0) / 1024.0
    fftInplace(re, im, FftN)
    var i = 0
    while i < FftN:
      sumR += re[i]
      sumI += im[i]
      i += 17

  let qr = int64(sumR * 100.0 + (if sumR < 0.0: -0.5 else: 0.5))
  let qi = int64(sumI * 100.0 + (if sumI < 0.0: -0.5 else: 0.5))
  echo "RESULT=", qr, ":", qi

main()
