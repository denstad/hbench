const K: array[64, uint32] = [
  0x428a2f98'u32, 0x71374491'u32, 0xb5c0fbcf'u32, 0xe9b5dba5'u32,
  0x3956c25b'u32, 0x59f111f1'u32, 0x923f82a4'u32, 0xab1c5ed5'u32,
  0xd807aa98'u32, 0x12835b01'u32, 0x243185be'u32, 0x550c7dc3'u32,
  0x72be5d74'u32, 0x80deb1fe'u32, 0x9bdc06a7'u32, 0xc19bf174'u32,
  0xe49b69c1'u32, 0xefbe4786'u32, 0x0fc19dc6'u32, 0x240ca1cc'u32,
  0x2de92c6f'u32, 0x4a7484aa'u32, 0x5cb0a9dc'u32, 0x76f988da'u32,
  0x983e5152'u32, 0xa831c66d'u32, 0xb00327c8'u32, 0xbf597fc7'u32,
  0xc6e00bf3'u32, 0xd5a79147'u32, 0x06ca6351'u32, 0x14292967'u32,
  0x27b70a85'u32, 0x2e1b2138'u32, 0x4d2c6dfc'u32, 0x53380d13'u32,
  0x650a7354'u32, 0x766a0abb'u32, 0x81c2c92e'u32, 0x92722c85'u32,
  0xa2bfe8a1'u32, 0xa81a664b'u32, 0xc24b8b70'u32, 0xc76c51a3'u32,
  0xd192e819'u32, 0xd6990624'u32, 0xf40e3585'u32, 0x106aa070'u32,
  0x19a4c116'u32, 0x1e376c08'u32, 0x2748774c'u32, 0x34b0bcb5'u32,
  0x391c0cb3'u32, 0x4ed8aa4a'u32, 0x5b9cca4f'u32, 0x682e6ff3'u32,
  0x748f82ee'u32, 0x78a5636f'u32, 0x84c87814'u32, 0x8cc70208'u32,
  0x90befffa'u32, 0xa4506ceb'u32, 0xbef9a3f7'u32, 0xc67178f2'u32,
]

proc rotr32(x, n: uint32): uint32 {.inline.} =
  (x shr n) or (x shl (32'u32 - n))

type
  Sha256 = object
    h: array[8, uint32]
    buf: array[64, uint8]
    bufLen: int
    totalLen: uint64

proc sha256Init(s: var Sha256) =
  s.h = [
    0x6a09e667'u32, 0xbb67ae85'u32, 0x3c6ef372'u32, 0xa54ff53a'u32,
    0x510e527f'u32, 0x9b05688c'u32, 0x1f83d9ab'u32, 0x5be0cd19'u32,
  ]
  s.bufLen = 0
  s.totalLen = 0'u64

proc sha256Compress(s: var Sha256, blk: ptr UncheckedArray[uint8], off: int) =
  var w: array[64, uint32]
  for i in 0 ..< 16:
    let b = off + i * 4
    w[i] = (uint32(blk[b]) shl 24) or (uint32(blk[b + 1]) shl 16) or
           (uint32(blk[b + 2]) shl 8) or uint32(blk[b + 3])
  for i in 16 ..< 64:
    let s0 = rotr32(w[i - 15], 7'u32) xor rotr32(w[i - 15], 18'u32) xor (w[i - 15] shr 3)
    let s1 = rotr32(w[i - 2], 17'u32) xor rotr32(w[i - 2], 19'u32) xor (w[i - 2] shr 10)
    w[i] = w[i - 16] + s0 + w[i - 7] + s1

  var
    a = s.h[0]
    b = s.h[1]
    c = s.h[2]
    d = s.h[3]
    e = s.h[4]
    f = s.h[5]
    g = s.h[6]
    h = s.h[7]

  for i in 0 ..< 64:
    let s1 = rotr32(e, 6'u32) xor rotr32(e, 11'u32) xor rotr32(e, 25'u32)
    let ch = (e and f) xor ((not e) and g)
    let t1 = h + s1 + ch + K[i] + w[i]
    let s0 = rotr32(a, 2'u32) xor rotr32(a, 13'u32) xor rotr32(a, 22'u32)
    let maj = (a and b) xor (a and c) xor (b and c)
    let t2 = s0 + maj
    h = g
    g = f
    f = e
    e = d + t1
    d = c
    c = b
    b = a
    a = t1 + t2

  s.h[0] += a
  s.h[1] += b
  s.h[2] += c
  s.h[3] += d
  s.h[4] += e
  s.h[5] += f
  s.h[6] += g
  s.h[7] += h

proc sha256Update(s: var Sha256, data: seq[uint8]) =
  let dataLen = data.len
  let raw = cast[ptr UncheckedArray[uint8]](unsafeAddr data[0])
  let bufPtr = cast[ptr UncheckedArray[uint8]](addr s.buf[0])
  s.totalLen += uint64(dataLen)
  var off = 0
  if s.bufLen > 0:
    let need = 64 - s.bufLen
    let take = if dataLen < need: dataLen else: need
    copyMem(addr s.buf[s.bufLen], unsafeAddr data[0], take)
    s.bufLen += take
    off += take
    if s.bufLen == 64:
      sha256Compress(s, bufPtr, 0)
      s.bufLen = 0
  while off + 64 <= dataLen:
    sha256Compress(s, raw, off)
    off += 64
  if off < dataLen:
    let rem = dataLen - off
    copyMem(addr s.buf[s.bufLen], unsafeAddr data[off], rem)
    s.bufLen += rem

proc sha256Finish(s: var Sha256): array[32, uint8] =
  let bits = s.totalLen * 8'u64
  let bufPtr = cast[ptr UncheckedArray[uint8]](addr s.buf[0])
  s.buf[s.bufLen] = 0x80'u8
  inc s.bufLen
  if s.bufLen > 56:
    while s.bufLen < 64:
      s.buf[s.bufLen] = 0'u8
      inc s.bufLen
    sha256Compress(s, bufPtr, 0)
    s.bufLen = 0
  while s.bufLen < 56:
    s.buf[s.bufLen] = 0'u8
    inc s.bufLen
  for i in 0 ..< 8:
    s.buf[56 + i] = uint8((bits shr (56 - i * 8)) and 0xFF'u64)
  sha256Compress(s, bufPtr, 0)
  for i in 0 ..< 8:
    result[i * 4] = uint8(s.h[i] shr 24)
    result[i * 4 + 1] = uint8((s.h[i] shr 16) and 0xFF'u32)
    result[i * 4 + 2] = uint8((s.h[i] shr 8) and 0xFF'u32)
    result[i * 4 + 3] = uint8(s.h[i] and 0xFF'u32)

proc main() =
  const chunkLen = 1048576
  var chunk = newSeqUninit[uint8](chunkLen)
  for i in 0 ..< chunkLen:
    let u = uint32(i)
    chunk[i] = uint8(((u * 31'u32 + 17'u32) xor (u shr 7)) and 0xFF'u32)

  var st: Sha256
  sha256Init(st)
  for r in 0 ..< 128:
    sha256Update(st, chunk)
  let digest = sha256Finish(st)

  const hex = "0123456789abcdef"
  var outStr = newString(64)
  for i in 0 ..< 32:
    outStr[i * 2] = hex[int(digest[i] shr 4)]
    outStr[i * 2 + 1] = hex[int(digest[i] and 0x0F'u8)]
  echo "RESULT=", outStr

main()
