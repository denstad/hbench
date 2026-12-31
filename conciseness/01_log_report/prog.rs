use std::collections::HashMap;
use std::io::{self, BufRead};

struct Acc {
    errors: i64,
    bytes: i64,
    lats: Vec<i64>,
}

struct Row {
    service: String,
    count: i64,
    errors: i64,
    bytes: i64,
    min_ms: i64,
    avg_ms: i64,
    p95_ms: i64,
    max_ms: i64,
}

fn parse_u64(s: &str) -> Option<i64> {
    if s.is_empty() || !s.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    s.parse::<i64>().ok()
}

fn escape_json(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for b in s.bytes() {
        match b {
            b'"' => out.push_str("\\\""),
            b'\\' => out.push_str("\\\\"),
            0x08 => out.push_str("\\b"),
            0x0c => out.push_str("\\f"),
            b'\n' => out.push_str("\\n"),
            b'\r' => out.push_str("\\r"),
            b'\t' => out.push_str("\\t"),
            c if c < 0x20 => out.push_str(&format!("\\u{:04x}", c)),
            c => out.push(c as char),
        }
    }
    out.push('"');
    out
}

fn main() {
    let mut header_seen = false;
    let mut matched: i64 = 0;
    let mut filtered: i64 = 0;
    let mut malformed: i64 = 0;
    let mut groups: HashMap<String, Acc> = HashMap::new();

    for line_res in io::stdin().lock().lines() {
        let raw = line_res.unwrap();
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if !header_seen && line == "ts,env,service,path,status,latency_ms,bytes" {
            header_seen = true;
            continue;
        }
        let parts: Vec<&str> = line.split(',').collect();
        if parts.len() != 7 {
            malformed += 1;
            continue;
        }
        let (ts, status, lat, nbytes) = match (
            parse_u64(parts[0]),
            parse_u64(parts[4]),
            parse_u64(parts[5]),
            parse_u64(parts[6]),
        ) {
            (Some(a), Some(b), Some(c), Some(d)) => (a, b, c, d),
            _ => {
                malformed += 1;
                continue;
            }
        };
        let _ = ts;
        if parts[1].is_empty() || parts[2].is_empty() || parts[3].is_empty() || !(100..=599).contains(&status) {
            malformed += 1;
            continue;
        }
        if parts[1] != "prod" || parts[3] == "/health" {
            filtered += 1;
            continue;
        }
        matched += 1;
        let g = groups.entry(parts[2].to_string()).or_insert(Acc {
            errors: 0,
            bytes: 0,
            lats: Vec::new(),
        });
        if status >= 500 {
            g.errors += 1;
        }
        g.bytes += nbytes;
        g.lats.push(lat);
    }

    let mut rows: Vec<Row> = groups
        .into_iter()
        .map(|(service, mut g)| {
            g.lats.sort_unstable();
            let count = g.lats.len() as i64;
            let sum: i64 = g.lats.iter().sum();
            let idx = (((95 * count + 99) / 100) - 1).clamp(0, count - 1) as usize;
            Row {
                service,
                count,
                errors: g.errors,
                bytes: g.bytes,
                min_ms: g.lats[0],
                avg_ms: sum / count,
                p95_ms: g.lats[idx],
                max_ms: g.lats[g.lats.len() - 1],
            }
        })
        .collect();

    rows.sort_by(|a, b| {
        b.errors
            .cmp(&a.errors)
            .then_with(|| b.p95_ms.cmp(&a.p95_ms))
            .then_with(|| a.service.cmp(&b.service))
    });

    print!(
        "RESULT={{\"matched\":{},\"filtered\":{},\"malformed\":{},\"services\":[",
        matched, filtered, malformed
    );
    for (i, r) in rows.iter().enumerate() {
        if i > 0 {
            print!(",");
        }
        print!(
            "{{\"service\":{},\"count\":{},\"errors\":{},\"bytes\":{},\"min_ms\":{},\"avg_ms\":{},\"p95_ms\":{},\"max_ms\":{}}}",
            escape_json(&r.service), r.count, r.errors, r.bytes, r.min_ms, r.avg_ms, r.p95_ms, r.max_ms
        );
    }
    println!("]}}");
}
