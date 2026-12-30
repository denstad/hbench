type
  HashMap = object
    keys: seq[uint64]
    vals: seq[uint64]
    states: seq[uint8]
    cap: int
    count: int
    used: int

proc mix64(x: uint64): uint64 {.inline.} =
  var z = x + 0x9E3779B97F4A7C15'u64
  z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9'u64
  z = (z xor (z shr 27)) * 0x94D049BB133111EB'u64
  z xor (z shr 31)

proc hmAlloc(m: var HashMap, cap: int) =
  m.keys = newSeqUninit[uint64](cap)
  m.vals = newSeqUninit[uint64](cap)
  m.states = newSeq[uint8](cap)
  m.cap = cap
  m.count = 0
  m.used = 0

proc hmPut(m: var HashMap, key, val: uint64)

proc hmRehash(m: var HashMap, newCap: int) =
  let ok = move(m.keys)
  let ov = move(m.vals)
  let os = move(m.states)
  let ocap = m.cap
  hmAlloc(m, newCap)
  for i in 0 ..< ocap:
    if os[i] == 1'u8:
      hmPut(m, ok[i], ov[i])

proc hmPut(m: var HashMap, key, val: uint64) =
  if (m.used + 1) * 10 >= m.cap * 7:
    let nextCap = if m.count * 2 < m.cap: m.cap else: m.cap * 2
    hmRehash(m, nextCap)
  let mask = uint64(m.cap - 1)
  var idx = int(mix64(key) and mask)
  var firstTomb = -1
  while true:
    let st = m.states[idx]
    if st == 0'u8:
      let target = if firstTomb != -1: firstTomb else: idx
      if firstTomb == -1:
        inc m.used
      m.keys[target] = key
      m.vals[target] = val
      m.states[target] = 1'u8
      inc m.count
      return
    if st == 1'u8 and m.keys[idx] == key:
      m.vals[idx] = val
      return
    if st == 2'u8 and firstTomb == -1:
      firstTomb = idx
    idx = (idx + 1) and int(mask)

proc hmGet(m: HashMap, key: uint64, outVal: var uint64): bool {.inline.} =
  let mask = uint64(m.cap - 1)
  var idx = int(mix64(key) and mask)
  while true:
    let st = m.states[idx]
    if st == 0'u8:
      return false
    if st == 1'u8 and m.keys[idx] == key:
      outVal = m.vals[idx]
      return true
    idx = (idx + 1) and int(mask)

proc hmDel(m: var HashMap, key: uint64): bool {.inline.} =
  let mask = uint64(m.cap - 1)
  var idx = int(mix64(key) and mask)
  while true:
    let st = m.states[idx]
    if st == 0'u8:
      return false
    if st == 1'u8 and m.keys[idx] == key:
      m.states[idx] = 2'u8
      dec m.count
      return true
    idx = (idx + 1) and int(mask)

proc main() =
  var m: HashMap
  hmAlloc(m, 16)

  for i in 0'u64 ..< 1_500_000'u64:
    hmPut(m, mix64(i + 1'u64), i * 3'u64 + 7'u64)
  for i in 0'u64 ..< 500_000'u64:
    discard hmDel(m, mix64(i + 1'u64))
  for i in 1_500_000'u64 ..< 2_000_000'u64:
    hmPut(m, mix64(i + 1'u64), i * 3'u64 + 7'u64)

  var found = 0'u64
  var vsum = 0'u64
  for i in 0'u64 ..< 2_000_000'u64:
    var v = 0'u64
    if hmGet(m, mix64(i + 1'u64), v):
      inc found
      vsum += v

  echo "RESULT=", m.count, ":", found, ":", vsum

main()
