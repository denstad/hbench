import Foundation

struct Acc {
    var errors: Int64 = 0
    var bytes: Int64 = 0
    var lats: [Int64] = []
}

struct Row {
    let service: String
    let count: Int64
    let errors: Int64
    let bytes: Int64
    let minMs: Int64
    let avgMs: Int64
    let p95Ms: Int64
    let maxMs: Int64
}

func parseU64(_ s: Substring) -> Int64? {
    guard !s.isEmpty, s.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else {
        return nil
    }
    return Int64(s)
}

var headerSeen = false
var matched: Int64 = 0
var filtered: Int64 = 0
var malformed: Int64 = 0
var groups: [String: Acc] = [:]

while let raw = readLine() {
    let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.isEmpty || line.first == "#" {
        continue
    }
    if !headerSeen && line == "ts,env,service,path,status,latency_ms,bytes" {
        headerSeen = true
        continue
    }
    let parts = line.split(separator: ",", omittingEmptySubsequences: false)
    guard parts.count == 7,
          parseU64(parts[0]) != nil,
          !parts[1].isEmpty, !parts[2].isEmpty, !parts[3].isEmpty,
          let status = parseU64(parts[4]), (100...599).contains(status),
          let lat = parseU64(parts[5]),
          let nbytes = parseU64(parts[6])
    else {
        malformed += 1
        continue
    }
    if parts[1] != "prod" || parts[3] == "/health" {
        filtered += 1
        continue
    }
    matched += 1
    let key = String(parts[2])
    var acc = groups[key, default: Acc()]
    if status >= 500 {
        acc.errors += 1
    }
    acc.bytes += nbytes
    acc.lats.append(lat)
    groups[key] = acc
}

var rows = groups.map { (service, g) -> Row in
    let lats = g.lats.sorted()
    let count = Int64(lats.count)
    let sum = lats.reduce(0, +)
    let idx = Int(min(max((95 * count + 99) / 100 - 1, 0), count - 1))
    return Row(
        service: service,
        count: count,
        errors: g.errors,
        bytes: g.bytes,
        minMs: lats[0],
        avgMs: sum / count,
        p95Ms: lats[idx],
        maxMs: lats[lats.count - 1]
    )
}

rows.sort { a, b in
    if a.errors != b.errors {
        return a.errors > b.errors
    }
    if a.p95Ms != b.p95Ms {
        return a.p95Ms > b.p95Ms
    }
    return a.service < b.service
}

func escapeJson(_ s: String) -> String {
    var out = "\""
    for b in s.utf8 {
        switch b {
        case 0x22: out += "\\\""
        case 0x5C: out += "\\\\"
        case 0x08: out += "\\b"
        case 0x0C: out += "\\f"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        case 0x00..<0x20: out += String(format: "\\u%04x", b)
        default: out.append(Character(UnicodeScalar(b)))
        }
    }
    out.append("\"")
    return out
}

let items = rows.map { r in
    "{\"service\":\(escapeJson(r.service)),\"count\":\(r.count),\"errors\":\(r.errors),"
        + "\"bytes\":\(r.bytes),\"min_ms\":\(r.minMs),\"avg_ms\":\(r.avgMs),"
        + "\"p95_ms\":\(r.p95Ms),\"max_ms\":\(r.maxMs)}"
}.joined(separator: ",")

print("RESULT={\"matched\":\(matched),\"filtered\":\(filtered),\"malformed\":\(malformed),\"services\":[\(items)]}")
