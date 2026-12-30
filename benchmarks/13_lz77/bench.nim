const
  CorpusLen = 16 * 1024 * 1024
  HashSize = 65536
  MaxDist = 32767
  MaxMatch = 131

proc loadU32Le(p: ptr UncheckedArray[uint8], off: int): uint32 {.inline.} =
  uint32(p[off]) or (uint32(p[off + 1]) shl 8) or
    (uint32(p[off + 2]) shl 16) or (uint32(p[off + 3]) shl 24)

proc hash4(v: uint32): int {.inline.} =
  int((v * 2654435761'u32) shr 16)

proc lz77Compress(src: seq[uint8], n: int, dst: var seq[uint8]): int =
  let s = cast[ptr UncheckedArray[uint8]](unsafeAddr src[0])
  var ht = newSeqUninit[uint32](HashSize)
  for i in 0 ..< HashSize:
    ht[i] = 0xFFFFFFFF'u32

  var ip = 0
  var op = 0
  var litStart = 0

  while ip + 4 <= n:
    let h = hash4(loadU32Le(s, ip))
    let cand = ht[h]
    ht[h] = uint32(ip)

    var bestLen = 0
    var bestDist = 0
    if cand != 0xFFFFFFFF'u32 and ip > int(cand) and (ip - int(cand)) <= MaxDist:
      let dist = ip - int(cand)
      var maxL = n - ip
      if maxL > MaxMatch:
        maxL = MaxMatch
      var mlen = 0
      let cPos = int(cand)
      while mlen < maxL and s[cPos + mlen] == s[ip + mlen]:
        inc mlen
      if mlen >= 4:
        bestLen = mlen
        bestDist = dist

    if bestLen >= 4:
      while litStart < ip:
        var chunk = ip - litStart
        if chunk > 128:
          chunk = 128
        dst[op] = uint8(chunk - 1)
        inc op
        copyMem(addr dst[op], unsafeAddr src[litStart], chunk)
        op += chunk
        litStart += chunk
      dst[op] = uint8(128 + (bestLen - 4))
      inc op
      dst[op] = uint8(bestDist and 0xFF)
      inc op
      dst[op] = uint8((bestDist shr 8) and 0xFF)
      inc op

      let nextIp = ip + bestLen
      var cur = ip + 1
      while cur < nextIp and cur + 4 <= n:
        ht[hash4(loadU32Le(s, cur))] = uint32(cur)
        inc cur
      ip = nextIp
      litStart = ip
    else:
      inc ip

  while litStart < n:
    var chunk = n - litStart
    if chunk > 128:
      chunk = 128
    dst[op] = uint8(chunk - 1)
    inc op
    copyMem(addr dst[op], unsafeAddr src[litStart], chunk)
    op += chunk
    litStart += chunk

  op

proc lz77Decompress(src: seq[uint8], compLen: int, dst: var seq[uint8]): int =
  var ip = 0
  var op = 0
  while ip < compLen:
    let tag = src[ip]
    inc ip
    if tag < 128'u8:
      let length = int(tag) + 1
      copyMem(addr dst[op], unsafeAddr src[ip], length)
      ip += length
      op += length
    else:
      let length = int(tag - 128'u8) + 4
      let dist = int(src[ip]) or (int(src[ip + 1]) shl 8)
      ip += 2
      let matchPos = op - dist
      for k in 0 ..< length:
        dst[op + k] = dst[matchPos + k]
      op += length
  op

proc main() =
  var src = newSeqUninit[uint8](CorpusLen)
  var comp = newSeqUninit[uint8](CorpusLen + CorpusLen div 32 + 64)
  var dec = newSeqUninit[uint8](CorpusLen)

  let phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n"
  let plen = phrase.len
  var rng = 0x123456789ABCDEF0'u64
  var pos = 0
  while pos < CorpusLen:
    rng += 0x9E3779B97F4A7C15'u64
    var z = rng
    z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9'u64
    z = (z xor (z shr 27)) * 0x94D049BB133111EB'u64
    z = z xor (z shr 31)
    if (z and 3'u64) != 0'u64:
      var take = CorpusLen - pos
      if take > plen:
        take = plen
      copyMem(addr src[pos], unsafeAddr phrase[0], take)
      if take > 12:
        src[pos + 11] = uint8(ord('0') + int((z shr 4) and 7'u64))
      pos += take
    else:
      var run = 8 + int((z shr 8) and 15'u64)
      if run > CorpusLen - pos:
        run = CorpusLen - pos
      for k in 0 ..< run:
        let shift = (k and 7) * 8
        src[pos + k] = uint8(((z shr shift) xor uint64(pos + k)) and 0xFF'u64)
      pos += run

  let compLen = lz77Compress(src, CorpusLen, comp)
  let decLen = lz77Decompress(comp, compLen, dec)
  if decLen != CorpusLen or not equalMem(addr src[0], addr dec[0], CorpusLen):
    quit(1)

  var h = 14695981039346656037'u64
  for i in 0 ..< CorpusLen:
    h = (h xor uint64(dec[i])) * 1099511628211'u64

  echo "RESULT=", compLen, ":", h

main()
