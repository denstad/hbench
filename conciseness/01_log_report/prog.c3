module prog;
import std::io;
import std::collections::list;
import std::collections::map;
import std::sort;

struct ServiceStats
{
	String name;
	long count;
	long errors;
	long bytes;
	long sum_lat;
	List{long} lats;
	long min_ms;
	long avg_ms;
	long p95_ms;
	long max_ms;
}

fn bool parse_u64(String s, long* out)
{
	if (s.len == 0) return false;
	long v = 0;
	foreach (ch : s)
	{
		if (ch < '0' || ch > '9') return false;
		v = v * 10 + (long)(ch - '0');
	}
	*out = v;
	return true;
}

fn int cmp_service(ServiceStats a, ServiceStats b)
{
	if (a.errors != b.errors) return a.errors < b.errors ? 1 : -1;
	if (a.p95_ms != b.p95_ms) return a.p95_ms < b.p95_ms ? 1 : -1;
	return a.name.compare_to(b.name);
}

fn void write_json_str(DString* out, String s)
{
	out.append_char('"');
	foreach (c : s)
	{
		switch (c)
		{
			case '"': out.append("\\\"");
			case '\\': out.append("\\\\");
			case '\b': out.append("\\b");
			case '\f': out.append("\\f");
			case '\n': out.append("\\n");
			case '\r': out.append("\\r");
			case '\t': out.append("\\t");
			default:
				if (c < 0x20)
				{
					out.appendf("\\u%04x", (uint)c);
				}
				else
				{
					out.append_char(c);
				}
		}
	}
	out.append_char('"');
}

fn int main()
{
	bool header_seen = false;
	long matched = 0;
	long filtered = 0;
	long malformed = 0;

	HashMap{String, sz} index;
	index.tinit();
	List{ServiceStats} svcs;
	svcs.tinit();

	while (try raw = io::treadline())
	{
		String line = raw.trim();
		if (line.len == 0 || line[0] == '#') continue;
		if (!header_seen && line == "ts,env,service,path,status,latency_ms,bytes")
		{
			header_seen = true;
			continue;
		}

		String[] fields = line.tsplit(",");
		long ts = 0;
		long status = 0;
		long lat = 0;
		long nbytes = 0;
		if (fields.len != 7 || !parse_u64(fields[0], &ts) || fields[1].len == 0 ||
			fields[2].len == 0 || fields[3].len == 0 || !parse_u64(fields[4], &status) ||
			status < 100 || status > 599 || !parse_u64(fields[5], &lat) || !parse_u64(fields[6], &nbytes))
		{
			malformed++;
			continue;
		}
		if (fields[1] != "prod" || fields[3] == "/health")
		{
			filtered++;
			continue;
		}

		matched++;
		sz idx;
		if (try found = index.get(fields[2]))
		{
			idx = found;
		}
		else
		{
			idx = svcs.len();
			index.set(fields[2], idx);
			ServiceStats item = { .name = fields[2] };
			item.lats.tinit();
			svcs.push(item);
		}

		ServiceStats* s = svcs.get_ref(idx);
		s.count++;
		s.lats.push(lat);
		if (status >= 500) s.errors++;
		s.bytes += nbytes;
		s.sum_lat += lat;
	}

	foreach (&s : svcs)
	{
		long[] lats = s.lats.array_view();
		sort::quicksort(lats);
		sz n = lats.len;
		sz p_idx = (sz)((95 * (long)n + 99) / 100 - 1);
		if (p_idx >= n) p_idx = n - 1;
		s.min_ms = lats[0];
		s.avg_ms = s.sum_lat / (long)n;
		s.p95_ms = lats[p_idx];
		s.max_ms = lats[n - 1];
	}

	ServiceStats[] sorted = svcs.array_view();
	sort::quicksort(sorted, &cmp_service);

	DString out = dstring::temp_with_capacity(512);
	out.appendf("RESULT={\"matched\":%d,\"filtered\":%d,\"malformed\":%d,\"services\":[",
		matched, filtered, malformed);
	foreach (i, s : sorted)
	{
		if (i > 0) out.append_char(',');
		out.append("{\"service\":");
		write_json_str(&out, s.name);
		out.appendf(",\"count\":%d,\"errors\":%d,\"bytes\":%d,\"min_ms\":%d,\"avg_ms\":%d,\"p95_ms\":%d,\"max_ms\":%d}",
			s.count, s.errors, s.bytes, s.min_ms, s.avg_ms, s.p95_ms, s.max_ms);
	}
	out.append("]}");
	io::printn(out.str_view());
	return 0;
}
