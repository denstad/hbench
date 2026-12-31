using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;

class Acc {
    public long Errors;
    public long Bytes;
    public List<long> Lats = new List<long>();
}

record Row(string Service, long Count, long Errors, long Bytes, long MinMs, long AvgMs, long P95Ms, long MaxMs);

class Prog {
    static bool TryParseU64(string s, out long val) {
        val = 0;
        if (s.Length == 0) return false;
        long v = 0;
        foreach (char c in s) {
            if (c < '0' || c > '9') return false;
            v = v * 10 + (c - '0');
        }
        val = v;
        return true;
    }

    static void Main() {
        bool headerSeen = false;
        long matched = 0, filtered = 0, malformed = 0;
        var groups = new Dictionary<string, Acc>(StringComparer.Ordinal);

        string raw;
        while ((raw = Console.ReadLine()) != null) {
            string line = raw.Trim();
            if (line.Length == 0 || line[0] == '#') continue;
            if (!headerSeen && line == "ts,env,service,path,status,latency_ms,bytes") {
                headerSeen = true;
                continue;
            }
            string[] parts = line.Split(',');
            if (parts.Length != 7 || !TryParseU64(parts[0], out _) ||
                parts[1].Length == 0 || parts[2].Length == 0 || parts[3].Length == 0 ||
                !TryParseU64(parts[4], out long status) || status < 100 || status > 599 ||
                !TryParseU64(parts[5], out long lat) || !TryParseU64(parts[6], out long nbytes)) {
                malformed++;
                continue;
            }
            if (parts[1] != "prod" || parts[3] == "/health") {
                filtered++;
                continue;
            }
            matched++;
            if (!groups.TryGetValue(parts[2], out var g)) {
                g = new Acc();
                groups[parts[2]] = g;
            }
            if (status >= 500) g.Errors++;
            g.Bytes += nbytes;
            g.Lats.Add(lat);
        }

        var rows = new List<Row>(groups.Count);
        foreach (var kv in groups) {
            var lats = kv.Value.Lats;
            lats.Sort();
            long cnt = lats.Count;
            long sum = lats.Sum();
            int idx = (int)Math.Clamp((95 * cnt + 99) / 100 - 1, 0, cnt - 1);
            rows.Add(new Row(
                kv.Key, cnt, kv.Value.Errors, kv.Value.Bytes,
                lats[0], sum / cnt, lats[idx], lats[lats.Count - 1]
            ));
        }

        rows.Sort((a, b) => {
            int c = b.Errors.CompareTo(a.Errors);
            if (c != 0) return c;
            c = b.P95Ms.CompareTo(a.P95Ms);
            if (c != 0) return c;
            return string.CompareOrdinal(a.Service, b.Service);
        });

        var jsonOpts = new JsonSerializerOptions { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
        var sb = new StringBuilder(512);
        sb.Append($"RESULT={{\"matched\":{matched},\"filtered\":{filtered},\"malformed\":{malformed},\"services\":[");
        for (int i = 0; i < rows.Count; i++) {
            var r = rows[i];
            if (i > 0) sb.Append(',');
            sb.Append($"{{\"service\":{JsonSerializer.Serialize(r.Service, jsonOpts)},\"count\":{r.Count},\"errors\":{r.Errors},");
            sb.Append($"\"bytes\":{r.Bytes},\"min_ms\":{r.MinMs},\"avg_ms\":{r.AvgMs},");
            sb.Append($"\"p95_ms\":{r.P95Ms},\"max_ms\":{r.MaxMs}}}");
        }
        sb.Append("]}");
        Console.WriteLine(sb.ToString());
    }
}
