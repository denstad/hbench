const
  OpChar = 0'u8
  OpRange = 1'u8
  OpAny = 2'u8
  OpSplit = 3'u8
  OpJmp = 4'u8
  OpMatch = 5'u8

type
  Inst = object
    op: uint8
    c1: uint8
    c2: uint8
    pad: uint8
    x: uint16
    y: uint16

const Prog: array[29, Inst] = [
  # 0..2: .*
  Inst(op: OpSplit, x: 3, y: 1),
  Inst(op: OpAny),
  Inst(op: OpJmp, x: 0),
  # 3..12: (err|warn)
  Inst(op: OpSplit, x: 4, y: 8),
  Inst(op: OpChar, c1: uint8('e')),
  Inst(op: OpChar, c1: uint8('r')),
  Inst(op: OpChar, c1: uint8('r')),
  Inst(op: OpJmp, x: 12),
  Inst(op: OpChar, c1: uint8('w')),
  Inst(op: OpChar, c1: uint8('a')),
  Inst(op: OpChar, c1: uint8('r')),
  Inst(op: OpChar, c1: uint8('n')),
  # 12..13: [0-9]+
  Inst(op: OpRange, c1: uint8('0'), c2: uint8('9')),
  Inst(op: OpSplit, x: 12, y: 14),
  # 14: ':'
  Inst(op: OpChar, c1: uint8(':')),
  # 15..16: [a-z]+
  Inst(op: OpRange, c1: uint8('a'), c2: uint8('z')),
  Inst(op: OpSplit, x: 15, y: 17),
  # 17..22: (dx|vk)
  Inst(op: OpSplit, x: 18, y: 21),
  Inst(op: OpChar, c1: uint8('d')),
  Inst(op: OpChar, c1: uint8('x')),
  Inst(op: OpJmp, x: 23),
  Inst(op: OpChar, c1: uint8('v')),
  Inst(op: OpChar, c1: uint8('k')),
  # 23..26: ([0-9]|[a-f])+
  Inst(op: OpSplit, x: 24, y: 26),
  Inst(op: OpRange, c1: uint8('0'), c2: uint8('9')),
  Inst(op: OpJmp, x: 27),
  Inst(op: OpRange, c1: uint8('a'), c2: uint8('f')),
  Inst(op: OpSplit, x: 23, y: 28),
  # 28: MATCH
  Inst(op: OpMatch),
]

const
  NumStates = 29
  NumLines = 400_000
  LineLen = 64

proc addState(
  list: var array[NumStates, uint16],
  listLen: var int,
  visited: var array[NumStates, uint32],
  gen: uint32,
  pc: uint16
) {.inline.} =
  var stack: array[64, uint16]
  var sp = 0
  stack[sp] = pc
  inc sp
  while sp > 0:
    dec sp
    let s = int(stack[sp])
    if visited[s] == gen:
      continue
    visited[s] = gen
    let op = Prog[s].op
    if op == OpSplit:
      stack[sp] = Prog[s].y
      inc sp
      stack[sp] = Prog[s].x
      inc sp
    elif op == OpJmp:
      stack[sp] = Prog[s].x
      inc sp
    else:
      list[listLen] = uint16(s)
      inc listLen

proc nfaMatch(
  line: array[LineLen, uint8],
  visited: var array[NumStates, uint32],
  genIo: var uint32
): bool =
  var cur: array[NumStates, uint16]
  var nxt: array[NumStates, uint16]
  var curLen = 0
  inc genIo
  var gen = genIo
  addState(cur, curLen, visited, gen, 0'u16)

  for i in 0 ..< LineLen:
    let ch = line[i]
    var nxtLen = 0
    inc genIo
    gen = genIo
    for k in 0 ..< curLen:
      let s = int(cur[k])
      let op = Prog[s].op
      if op == OpMatch:
        return true
      elif op == OpChar:
        if ch == Prog[s].c1:
          addState(nxt, nxtLen, visited, gen, uint16(s + 1))
      elif op == OpRange:
        if ch >= Prog[s].c1 and ch <= Prog[s].c2:
          addState(nxt, nxtLen, visited, gen, uint16(s + 1))
      elif op == OpAny:
        addState(nxt, nxtLen, visited, gen, uint16(s + 1))
    curLen = nxtLen
    for k in 0 ..< curLen:
      cur[k] = nxt[k]
    if curLen == 0:
      return false

  for k in 0 ..< curLen:
    if Prog[int(cur[k])].op == OpMatch:
      return true
  false

proc splitmix64(st: var uint64): uint64 {.inline.} =
  st += 0x9E3779B97F4A7C15'u64
  var z = st
  z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9'u64
  z = (z xor (z shr 27)) * 0x94D049BB133111EB'u64
  z xor (z shr 31)

proc main() =
  var line: array[LineLen, uint8]
  var visited: array[NumStates, uint32]
  var gen = 0'u32
  var rng = 0xCAFEBABE12345678'u64
  var matches = 0'u64
  var checksum = 14695981039346656037'u64

  const hex = "0123456789abcdef"

  for idx in 0'u32 ..< uint32(NumLines):
    let r0 = splitmix64(rng)
    let r1 = splitmix64(rng)
    for i in 0 ..< LineLen:
      line[i] = uint8(uint64(ord('a')) + ((r0 + uint64(i) * 7'u64 + uint64(idx)) mod 26'u64))

    var pos = int(r0 and 31'u64)
    let kind = int((r0 shr 8) and 7'u64)
    if kind < 5:
      if (kind and 1) == 0:
        line[pos] = uint8('e'); inc pos
        line[pos] = uint8('r'); inc pos
        line[pos] = uint8('r'); inc pos
      else:
        line[pos] = uint8('w'); inc pos
        line[pos] = uint8('a'); inc pos
        line[pos] = uint8('r'); inc pos
        line[pos] = uint8('n'); inc pos
      line[pos] = uint8(uint64(ord('0')) + (r1 mod 10'u64)); inc pos
      line[pos] = uint8(uint64(ord('0')) + ((r1 shr 4) mod 10'u64)); inc pos
      line[pos] = (if kind == 4: uint8('_') else: uint8(':'))
      inc pos
      line[pos] = uint8('s'); inc pos
      line[pos] = uint8('h'); inc pos
      line[pos] = uint8('d'); inc pos
      let tag = r1 and 3'u64
      if tag == 0'u64:
        line[pos] = uint8('d'); inc pos
        line[pos] = uint8('x'); inc pos
      elif tag == 1'u64:
        line[pos] = uint8('v'); inc pos
        line[pos] = uint8('k'); inc pos
      else:
        line[pos] = uint8('g'); inc pos
        line[pos] = uint8('l'); inc pos
      line[pos] = uint8(hex[int((r1 shr 8) and 15'u64)]); inc pos
      line[pos] = uint8(hex[int((r1 shr 12) and 15'u64)]); inc pos

    if nfaMatch(line, visited, gen):
      inc matches
      checksum = (checksum xor uint64(idx)) * 1099511628211'u64

  echo "RESULT=", matches, ":", checksum

main()
