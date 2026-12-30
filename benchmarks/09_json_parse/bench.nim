type
  Parser = object
    buf: ptr UncheckedArray[uint8]
    len: int
    pos: int
    objCount: int64
    strBytes: int64
    intSum: int64
    decSum: int64
    trueCount: int64

proc skipWs(p: var Parser) {.inline.} =
  while p.pos < p.len:
    let c = p.buf[p.pos]
    if c == uint8(' ') or c == uint8('\n') or c == uint8('\r') or c == uint8('\t'):
      inc p.pos
    else:
      break

proc parseString(p: var Parser) {.inline.} =
  inc p.pos
  while p.pos < p.len:
    let c = p.buf[p.pos]
    inc p.pos
    if c == uint8('"'):
      return
    if c == uint8('\\') and p.pos < p.len:
      inc p.pos
      inc p.strBytes
    else:
      inc p.strBytes

proc parseValue(p: var Parser)

proc parseObject(p: var Parser) =
  inc p.objCount
  inc p.pos
  skipWs(p)
  if p.pos < p.len and p.buf[p.pos] == uint8('}'):
    inc p.pos
    return
  while p.pos < p.len:
    skipWs(p)
    parseString(p)
    skipWs(p)
    if p.pos < p.len and p.buf[p.pos] == uint8(':'):
      inc p.pos
    parseValue(p)
    skipWs(p)
    if p.pos < p.len and p.buf[p.pos] == uint8(','):
      inc p.pos
    elif p.pos < p.len and p.buf[p.pos] == uint8('}'):
      inc p.pos
      return
    else:
      return

proc parseArray(p: var Parser) =
  inc p.pos
  skipWs(p)
  if p.pos < p.len and p.buf[p.pos] == uint8(']'):
    inc p.pos
    return
  while p.pos < p.len:
    parseValue(p)
    skipWs(p)
    if p.pos < p.len and p.buf[p.pos] == uint8(','):
      inc p.pos
    elif p.pos < p.len and p.buf[p.pos] == uint8(']'):
      inc p.pos
      return
    else:
      return

proc parseNumber(p: var Parser) {.inline.} =
  var sign = 1'i64
  if p.pos < p.len and p.buf[p.pos] == uint8('-'):
    sign = -1'i64
    inc p.pos
  var iv = 0'i64
  while p.pos < p.len:
    let c = p.buf[p.pos]
    if c >= uint8('0') and c <= uint8('9'):
      iv = iv * 10 + int64(c - uint8('0'))
      inc p.pos
    else:
      break
  if p.pos < p.len and p.buf[p.pos] == uint8('.'):
    inc p.pos
    var frac = 0'i64
    var digits = 0
    while p.pos < p.len:
      let c = p.buf[p.pos]
      if c >= uint8('0') and c <= uint8('9'):
        if digits < 2:
          frac = frac * 10 + int64(c - uint8('0'))
          inc digits
        inc p.pos
      else:
        break
    while digits < 2:
      frac *= 10
      inc digits
    p.decSum += sign * (iv * 100 + frac)
  else:
    p.intSum += sign * iv

proc parseValue(p: var Parser) =
  skipWs(p)
  if p.pos >= p.len:
    return
  let c = p.buf[p.pos]
  if c == uint8('{'):
    parseObject(p)
  elif c == uint8('['):
    parseArray(p)
  elif c == uint8('"'):
    parseString(p)
  elif c == uint8('t'):
    inc p.trueCount
    p.pos += 4
  elif c == uint8('f'):
    p.pos += 5
  elif c == uint8('n'):
    p.pos += 4
  else:
    parseNumber(p)

proc appendStr(dst: var seq[uint8], pos: int, s: string): int {.inline.} =
  var p = pos
  for i in 0 ..< s.len:
    dst[p] = uint8(s[i])
    inc p
  p

proc appendI64(dst: var seq[uint8], pos: int, val: int64): int {.inline.} =
  var p = pos
  var v = val
  if v < 0:
    dst[p] = uint8('-')
    inc p
    v = -v
  var tmp: array[32, uint8]
  var n = 0
  if v == 0:
    tmp[n] = uint8('0')
    inc n
  else:
    while v > 0:
      tmp[n] = uint8(uint8('0') + uint8(v mod 10))
      inc n
      v = v div 10
  while n > 0:
    dec n
    dst[p] = tmp[n]
    inc p
  p

proc main() =
  const count = 100_000'i64
  let cap = int(count) * 128 + 64
  var buf = newSeqUninit[uint8](cap)

  var pos = 0
  buf[pos] = uint8('[')
  inc pos
  for i in 0'i64 ..< count:
    if i > 0:
      buf[pos] = uint8(',')
      inc pos
    pos = appendStr(buf, pos, "{\"id\":")
    pos = appendI64(buf, pos, i)
    pos = appendStr(buf, pos,
      if i mod 3 != 0: ",\"active\":true,\"score\":"
      else: ",\"active\":false,\"score\":")
    pos = appendI64(buf, pos, (i * 17) mod 1000)
    buf[pos] = uint8('.')
    inc pos
    let frac = (i * 31) mod 100
    if frac < 10:
      buf[pos] = uint8('0')
      inc pos
    pos = appendI64(buf, pos, frac)
    pos = appendStr(buf, pos,
      if (i and 1) == 0: ",\"tags\":[\"alpha\","
      else: ",\"tags\":[\"gamma\",")
    pos = appendStr(buf, pos,
      if (i and 2) == 0: "\"beta\"],\"meta\":{\"x\":"
      else: "\"delta\"],\"meta\":{\"x\":")
    pos = appendI64(buf, pos, (i * 13) mod 500)
    pos = appendStr(buf, pos, ",\"y\":")
    pos = appendI64(buf, pos, -((i * 7) mod 500))
    pos = appendStr(buf, pos, "}}")
  buf[pos] = uint8(']')
  inc pos

  var p = Parser(
    buf: cast[ptr UncheckedArray[uint8]](addr buf[0]),
    len: pos,
    pos: 0,
    objCount: 0,
    strBytes: 0,
    intSum: 0,
    decSum: 0,
    trueCount: 0,
  )
  parseValue(p)

  echo "RESULT=", p.objCount, ":", p.strBytes, ":", p.intSum, ":", p.decSum, ":", p.trueCount

main()
