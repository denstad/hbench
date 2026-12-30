import std/typedthreads

const
  Iv: array[8, uint32] = [
    0x6A09E667'u32, 0xBB67AE85'u32, 0x3C6EF372'u32, 0xA54FF53A'u32,
    0x510E527F'u32, 0x9B05688C'u32, 0x1F83D9AB'u32, 0x5BE0CD19'u32,
  ]
  MsgPerm: array[16, int] = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]
  FlagChunkStart = 1'u32
  FlagChunkEnd = 2'u32
  FlagParent = 4'u32
  FlagRoot = 8'u32
  Threads = 16
  ChunkBytes = 4 * 1024 * 1024
  NumTasks = 64

proc rotr32(x, n: uint32): uint32 {.inline.} =
  (x shr n) or (x shl (32'u32 - n))

proc loadU32Le(p: ptr UncheckedArray[uint8], off: int): uint32 {.inline.} =
  uint32(p[off]) or (uint32(p[off + 1]) shl 8) or
    (uint32(p[off + 2]) shl 16) or (uint32(p[off + 3]) shl 24)

proc gFn(st: var array[16, uint32], a, b, c, d: int, mx, my: uint32) {.inline.} =
  st[a] = st[a] + st[b] + mx
  st[d] = rotr32(st[d] xor st[a], 16'u32)
  st[c] = st[c] + st[d]
  st[b] = rotr32(st[b] xor st[c], 12'u32)
  st[a] = st[a] + st[b] + my
  st[d] = rotr32(st[d] xor st[a], 8'u32)
  st[c] = st[c] + st[d]
  st[b] = rotr32(st[b] xor st[c], 7'u32)

proc blake3Compress(
  cv: array[8, uint32],
  blockWords: array[16, uint32],
  counter: uint64,
  blockLen: uint32,
  flags: uint32,
  outWords: var array[16, uint32]
) =
  var st: array[16, uint32]
  var m = blockWords
  for i in 0 ..< 8:
    st[i] = cv[i]
  st[8] = Iv[0]
  st[9] = Iv[1]
  st[10] = Iv[2]
  st[11] = Iv[3]
  st[12] = uint32(counter and 0xFFFFFFFF'u64)
  st[13] = uint32(counter shr 32)
  st[14] = blockLen
  st[15] = flags

  for r in 0 ..< 7:
    gFn(st, 0, 4, 8, 12, m[0], m[1])
    gFn(st, 1, 5, 9, 13, m[2], m[3])
    gFn(st, 2, 6, 10, 14, m[4], m[5])
    gFn(st, 3, 7, 11, 15, m[6], m[7])
    gFn(st, 0, 5, 10, 15, m[8], m[9])
    gFn(st, 1, 6, 11, 12, m[10], m[11])
    gFn(st, 2, 7, 8, 13, m[12], m[13])
    gFn(st, 3, 4, 9, 14, m[14], m[15])
    if r < 6:
      var tmp: array[16, uint32]
      for i in 0 ..< 16:
        tmp[i] = m[MsgPerm[i]]
      m = tmp

  for i in 0 ..< 8:
    outWords[i] = st[i] xor st[i + 8]
    outWords[i + 8] = st[i + 8] xor cv[i]

proc hashChunk1024(buf: ptr UncheckedArray[uint8], off: int, chunkCounter: uint64): array[8, uint32] =
  var cv = Iv
  var words: array[16, uint32]
  var outWords: array[16, uint32]
  for b in 0 ..< 16:
    let bp = off + b * 64
    for i in 0 ..< 16:
      words[i] = loadU32Le(buf, bp + i * 4)
    var fl = 0'u32
    if b == 0: fl = fl or FlagChunkStart
    if b == 15: fl = fl or FlagChunkEnd
    blake3Compress(cv, words, chunkCounter, 64'u32, fl, outWords)
    for i in 0 ..< 8:
      cv[i] = outWords[i]
  cv

type
  WorkerArgs = object
    tid: int
    buf: ptr UncheckedArray[uint8]
    digests: ptr UncheckedArray[uint8]

proc worker(w: ptr WorkerArgs) {.thread.} =
  var taskId = w.tid
  while taskId < NumTasks:
    var cvStack: array[32, array[8, uint32]]
    var stackLen = 0
    var localChunks = 0'u64
    let baseCounter = uint64(taskId) * 4096'u64

    var off = 0
    while off < ChunkBytes:
      var newCv = hashChunk1024(w.buf, off, baseCounter + localChunks)
      inc localChunks
      var totalChunks = localChunks
      while (totalChunks and 1'u64) == 0'u64:
        var words: array[16, uint32]
        var outWords: array[16, uint32]
        dec stackLen
        for i in 0 ..< 8:
          words[i] = cvStack[stackLen][i]
          words[8 + i] = newCv[i]
        var fl = FlagParent
        if totalChunks == 4096'u64 and stackLen == 0:
          fl = fl or FlagRoot
        blake3Compress(Iv, words, 0'u64, 64'u32, fl, outWords)
        for i in 0 ..< 8:
          newCv[i] = outWords[i]
        totalChunks = totalChunks shr 1
      cvStack[stackLen] = newCv
      inc stackLen
      off += 1024

    let dstOff = taskId * 32
    for i in 0 ..< 8:
      let word = cvStack[0][i]
      w.digests[dstOff + i * 4 + 0] = uint8(word and 0xFF'u32)
      w.digests[dstOff + i * 4 + 1] = uint8((word shr 8) and 0xFF'u32)
      w.digests[dstOff + i * 4 + 2] = uint8((word shr 16) and 0xFF'u32)
      w.digests[dstOff + i * 4 + 3] = uint8((word shr 24) and 0xFF'u32)
    taskId += Threads

proc main() =
  let buf = cast[ptr UncheckedArray[uint8]](allocShared(ChunkBytes))
  for i in 0 ..< ChunkBytes:
    let u = uint32(i)
    buf[i] = uint8(((u * 31'u32 + 17'u32) xor (u shr 7)) and 0xFF'u32)

  let digests = cast[ptr UncheckedArray[uint8]](allocShared(NumTasks * 32))
  var th: array[Threads, Thread[ptr WorkerArgs]]
  var args: array[Threads, WorkerArgs]
  for t in 0 ..< Threads:
    args[t] = WorkerArgs(tid: t, buf: buf, digests: digests)
    createThread(th[t], worker, addr args[t])
  for t in 0 ..< Threads:
    joinThread(th[t])

  var xorD: array[32, uint8]
  var fnv = 14695981039346656037'u64
  for t in 0 ..< NumTasks:
    for k in 0 ..< 32:
      let b = digests[t * 32 + k]
      xorD[k] = xorD[k] xor b
      fnv = (fnv xor uint64(b)) * 1099511628211'u64

  deallocShared(buf)
  deallocShared(digests)

  const hex = "0123456789abcdef"
  var outStr = newString(64)
  for k in 0 ..< 32:
    outStr[k * 2] = hex[int(xorD[k] shr 4)]
    outStr[k * 2 + 1] = hex[int(xorD[k] and 0x0F'u8)]
  echo "RESULT=", outStr, ":", fnv

main()
