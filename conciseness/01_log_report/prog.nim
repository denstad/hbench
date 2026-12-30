import std/[algorithm, json, strutils, tables]

type
  Acc = object
    errors: int64
    bytes: int64
    lats: seq[int64]

  ServiceStat = object
    service: string
    count: int64
    errors: int64
    bytes: int64
    min_ms: int64
    avg_ms: int64
    p95_ms: int64
    max_ms: int64

proc parseU64(s: string, outVal: var int64): bool =
  if s.len == 0:
    return false
  var v = 0'i64
  for c in s:
    if c < '0' or c > '9':
      return false
    v = v * 10 + int64(ord(c) - ord('0'))
  outVal = v
  true

proc main() =
  var
    headerSeen = false
    matched = 0'i64
    filtered = 0'i64
    malformed = 0'i64
    groups = initTable[string, Acc]()

  for raw in stdin.lines:
    let line = raw.strip()
    if line.len == 0 or line[0] == '#':
      continue
    if not headerSeen and line == "ts,env,service,path,status,latency_ms,bytes":
      headerSeen = true
      continue
    let parts = line.split(',')
    var ts, status, lat, nbytes: int64
    if parts.len != 7 or not parseU64(parts[0], ts) or
        parts[1].len == 0 or parts[2].len == 0 or parts[3].len == 0 or
        not parseU64(parts[4], status) or status < 100 or status > 599 or
        not parseU64(parts[5], lat) or not parseU64(parts[6], nbytes):
      inc malformed
      continue
    if parts[1] != "prod" or parts[3] == "/health":
      inc filtered
      continue
    inc matched
    var g = addr groups.mgetOrPut(parts[2], Acc())
    if status >= 500:
      inc g.errors
    g.bytes += nbytes
    g.lats.add(lat)

  var services = newSeqOfCap[ServiceStat](groups.len)
  for name, g in groups.mpairs:
    g.lats.sort()
    let cnt = int64(g.lats.len)
    var sum = 0'i64
    for v in g.lats:
      sum += v
    let idx = clamp((95 * cnt + 99) div 100 - 1, 0'i64, cnt - 1)
    services.add(ServiceStat(
      service: name,
      count: cnt,
      errors: g.errors,
      bytes: g.bytes,
      min_ms: g.lats[0],
      avg_ms: sum div cnt,
      p95_ms: g.lats[int(idx)],
      max_ms: g.lats[^1],
    ))

  services.sort do (a, b: ServiceStat) -> int:
    result = cmp(b.errors, a.errors)
    if result == 0:
      result = cmp(b.p95_ms, a.p95_ms)
    if result == 0:
      result = cmp(a.service, b.service)

  let report = %*{
    "matched": matched,
    "filtered": filtered,
    "malformed": malformed,
    "services": services,
  }
  echo "RESULT=", $report

main()
