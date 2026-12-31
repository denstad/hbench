module main

import os
import strings

struct Acc {
mut:
	errors i64
	bytes  i64
	lats   []i64
}

struct Row {
	service string
	count   i64
	errors  i64
	bytes   i64
	min_ms  i64
	avg_ms  i64
	p95_ms  i64
	max_ms  i64
}

fn parse_u64(s string) ?i64 {
	if s.len == 0 {
		return none
	}
	mut v := i64(0)
	for c in s {
		if c < `0` || c > `9` {
			return none
		}
		v = v * 10 + i64(c - `0`)
	}
	return v
}

fn escape_json(s string) string {
	mut sb := strings.new_builder(s.len + 2)
	sb.write_u8(`"`)
	for c in s {
		match c {
			`"` { sb.write_string('\\"') }
			`\\` { sb.write_string('\\\\') }
			8 { sb.write_string('\\b') }
			12 { sb.write_string('\\f') }
			`\n` { sb.write_string('\\n') }
			`\r` { sb.write_string('\\r') }
			`\t` { sb.write_string('\\t') }
			else {
				if c < 32 {
					sb.write_string('\\u00${c:02x}')
				} else {
					sb.write_u8(c)
				}
			}
		}
	}
	sb.write_u8(`"`)
	return sb.str()
}

fn main() {
	raw_all := os.get_raw_lines_joined()
	mut header_seen := false
	mut matched := i64(0)
	mut filtered := i64(0)
	mut malformed := i64(0)
	mut groups := map[string]Acc{}

	for raw in raw_all.split_into_lines() {
		line := raw.trim_space()
		if line.len == 0 || line[0] == `#` {
			continue
		}
		if !header_seen && line == 'ts,env,service,path,status,latency_ms,bytes' {
			header_seen = true
			continue
		}
		parts := line.split(',')
		if parts.len != 7 {
			malformed++
			continue
		}
		_ := parse_u64(parts[0]) or {
			malformed++
			continue
		}
		status := parse_u64(parts[4]) or {
			malformed++
			continue
		}
		lat := parse_u64(parts[5]) or {
			malformed++
			continue
		}
		nbytes := parse_u64(parts[6]) or {
			malformed++
			continue
		}
		if parts[1].len == 0 || parts[2].len == 0 || parts[3].len == 0 || status < 100
			|| status > 599 {
			malformed++
			continue
		}
		if parts[1] != 'prod' || parts[3] == '/health' {
			filtered++
			continue
		}
		matched++
		mut g := groups[parts[2]]
		if status >= 500 {
			g.errors++
		}
		g.bytes += nbytes
		g.lats << lat
		groups[parts[2]] = g
	}

	mut rows := []Row{}
	for name, g in groups {
		mut lats := g.lats.clone()
		lats.sort()
		cnt := i64(lats.len)
		mut sum := i64(0)
		for v in lats {
			sum += v
		}
		mut idx := (95 * cnt + 99) / 100 - 1
		if idx < 0 {
			idx = 0
		} else if idx >= cnt {
			idx = cnt - 1
		}
		rows << Row{
			service: name
			count:   cnt
			errors:  g.errors
			bytes:   g.bytes
			min_ms:  lats[0]
			avg_ms:  sum / cnt
			p95_ms:  lats[int(idx)]
			max_ms:  lats[lats.len - 1]
		}
	}

	rows.sort_with_compare(fn (a &Row, b &Row) int {
		if a.errors != b.errors {
			return if a.errors > b.errors { -1 } else { 1 }
		}
		if a.p95_ms != b.p95_ms {
			return if a.p95_ms > b.p95_ms { -1 } else { 1 }
		}
		if a.service < b.service {
			return -1
		}
		return if a.service > b.service { 1 } else { 0 }
	})

	mut sb := strings.new_builder(512)
	sb.write_string('RESULT={"matched":${matched},"filtered":${filtered},"malformed":${malformed},"services":[')
	for i, r in rows {
		if i > 0 {
			sb.write_u8(`,`)
		}
		sb.write_string('{"service":${escape_json(r.service)},"count":${r.count},"errors":${r.errors},')
		sb.write_string('"bytes":${r.bytes},"min_ms":${r.min_ms},"avg_ms":${r.avg_ms},')
		sb.write_string('"p95_ms":${r.p95_ms},"max_ms":${r.max_ms}}')
	}
	sb.write_string(']}')
	println(sb.str())
}
