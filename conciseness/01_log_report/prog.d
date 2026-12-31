import std.algorithm : sort, sum, clamp;
import std.array : appender, split;
import std.format : formattedWrite;
import std.json : JSONValue;
import std.stdio : stdin, writeln;
import std.string : strip;

struct Acc {
    long errors;
    long bytes;
    long[] lats;
}

struct Row {
    string service;
    long count, errors, bytes, minMs, avgMs, p95Ms, maxMs;
}

bool parseU64(string s, out long val) {
    if (s.length == 0) return false;
    long v = 0;
    foreach (char c; s) {
        if (c < '0' || c > '9') return false;
        v = v * 10 + (c - '0');
    }
    val = v;
    return true;
}

void main() {
    bool headerSeen = false;
    long matched = 0, filtered = 0, malformed = 0;
    Acc[string] groups;

    foreach (raw; stdin.byLineCopy()) {
        auto line = raw.strip();
        if (line.length == 0 || line[0] == '#') continue;
        if (!headerSeen && line == "ts,env,service,path,status,latency_ms,bytes") {
            headerSeen = true;
            continue;
        }
        auto parts = line.split(",");
        long ts, status, lat, nbytes;
        if (parts.length != 7 || !parseU64(parts[0], ts) ||
            parts[1].length == 0 || parts[2].length == 0 || parts[3].length == 0 ||
            !parseU64(parts[4], status) || status < 100 || status > 599 ||
            !parseU64(parts[5], lat) || !parseU64(parts[6], nbytes)) {
            malformed++;
            continue;
        }
        if (parts[1] != "prod" || parts[3] == "/health") {
            filtered++;
            continue;
        }
        matched++;
        auto g = parts[2] in groups;
        if (g is null) {
            groups[parts[2]] = Acc(0, 0, []);
            g = parts[2] in groups;
        }
        if (status >= 500) g.errors++;
        g.bytes += nbytes;
        g.lats ~= lat;
    }

    Row[] rows;
    foreach (name, ref g; groups) {
        g.lats.sort();
        long cnt = cast(long) g.lats.length;
        long idx = clamp((95 * cnt + 99) / 100 - 1, 0L, cnt - 1);
        rows ~= Row(
            name, cnt, g.errors, g.bytes,
            g.lats[0], g.lats.sum / cnt, g.lats[cast(size_t) idx], g.lats[$ - 1]
        );
    }

    rows.sort!((a, b) {
        if (a.errors != b.errors) return a.errors > b.errors;
        if (a.p95Ms != b.p95Ms) return a.p95Ms > b.p95Ms;
        return a.service < b.service;
    });

    auto buf = appender!string();
    buf.formattedWrite(
        `RESULT={"matched":%d,"filtered":%d,"malformed":%d,"services":[`,
        matched, filtered, malformed
    );
    foreach (i, r; rows) {
        if (i > 0) buf.put(',');
        buf.formattedWrite(
            `{"service":%s,"count":%d,"errors":%d,"bytes":%d,"min_ms":%d,"avg_ms":%d,"p95_ms":%d,"max_ms":%d}`,
            JSONValue(r.service).toString(), r.count, r.errors, r.bytes, r.minMs, r.avgMs, r.p95Ms, r.maxMs
        );
    }
    buf.put("]}");
    writeln(buf.data);
}
