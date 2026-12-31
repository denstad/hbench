module bench;
import std::io;

struct Parser
{
	char* buf;
	usz len;
	usz pos;
	long obj_count;
	long str_bytes;
	long int_sum;
	long dec_sum;
	long true_count;
}

fn void skip_ws(Parser* p)
{
	while (p.pos < p.len)
	{
		char c = p.buf[p.pos];
		if (c == ' ' || c == '\n' || c == '\r' || c == '\t')
		{
			p.pos++;
		}
		else
		{
			break;
		}
	}
}

fn void parse_string(Parser* p)
{
	p.pos++;
	while (p.pos < p.len)
	{
		char c = p.buf[p.pos++];
		if (c == '"') return;
		if (c == '\\' && p.pos < p.len)
		{
			p.pos++;
			p.str_bytes++;
		}
		else
		{
			p.str_bytes++;
		}
	}
}

fn void parse_object(Parser* p)
{
	p.obj_count++;
	p.pos++;
	skip_ws(p);
	if (p.pos < p.len && p.buf[p.pos] == '}')
	{
		p.pos++;
		return;
	}
	while (p.pos < p.len)
	{
		skip_ws(p);
		parse_string(p);
		skip_ws(p);
		if (p.pos < p.len && p.buf[p.pos] == ':') p.pos++;
		parse_value(p);
		skip_ws(p);
		if (p.pos < p.len && p.buf[p.pos] == ',')
		{
			p.pos++;
		}
		else if (p.pos < p.len && p.buf[p.pos] == '}')
		{
			p.pos++;
			return;
		}
		else
		{
			return;
		}
	}
}

fn void parse_array(Parser* p)
{
	p.pos++;
	skip_ws(p);
	if (p.pos < p.len && p.buf[p.pos] == ']')
	{
		p.pos++;
		return;
	}
	while (p.pos < p.len)
	{
		parse_value(p);
		skip_ws(p);
		if (p.pos < p.len && p.buf[p.pos] == ',')
		{
			p.pos++;
		}
		else if (p.pos < p.len && p.buf[p.pos] == ']')
		{
			p.pos++;
			return;
		}
		else
		{
			return;
		}
	}
}

fn void parse_number(Parser* p)
{
	long sign = 1;
	if (p.pos < p.len && p.buf[p.pos] == '-')
	{
		sign = -1;
		p.pos++;
	}
	long iv = 0;
	while (p.pos < p.len)
	{
		char c = p.buf[p.pos];
		if (c >= '0' && c <= '9')
		{
			iv = iv * 10 + (long)(c - '0');
			p.pos++;
		}
		else
		{
			break;
		}
	}
	if (p.pos < p.len && p.buf[p.pos] == '.')
	{
		p.pos++;
		long frac = 0;
		int digits = 0;
		while (p.pos < p.len)
		{
			char c = p.buf[p.pos];
			if (c >= '0' && c <= '9')
			{
				if (digits < 2)
				{
					frac = frac * 10 + (long)(c - '0');
					digits++;
				}
				p.pos++;
			}
			else
			{
				break;
			}
		}
		while (digits < 2)
		{
			frac *= 10;
			digits++;
		}
		p.dec_sum += sign * (iv * 100 + frac);
	}
	else
	{
		p.int_sum += sign * iv;
	}
}

fn void parse_value(Parser* p)
{
	skip_ws(p);
	if (p.pos >= p.len) return;
	char c = p.buf[p.pos];
	if (c == '{')
	{
		parse_object(p);
	}
	else if (c == '[')
	{
		parse_array(p);
	}
	else if (c == '"')
	{
		parse_string(p);
	}
	else if (c == 't')
	{
		p.true_count++;
		p.pos += 4;
	}
	else if (c == 'f')
	{
		p.pos += 5;
	}
	else if (c == 'n')
	{
		p.pos += 4;
	}
	else
	{
		parse_number(p);
	}
}

fn usz append_str(char* dst, usz pos, String s)
{
	foreach (ch : s)
	{
		dst[pos++] = ch;
	}
	return pos;
}

fn usz append_i64(char* dst, usz pos, long v)
{
	if (v < 0)
	{
		dst[pos++] = '-';
		v = -v;
	}
	char[32] tmp;
	usz n = 0;
	if (v == 0)
	{
		tmp[n++] = '0';
	}
	else
	{
		while (v > 0)
		{
			tmp[n++] = (char)('0' + (v % 10));
			v /= 10;
		}
	}
	while (n > 0) dst[pos++] = tmp[--n];
	return pos;
}

fn int main()
{
	const long COUNT = 100000;
	usz cap = (usz)COUNT * 128 + 64;
	char* buf = mem::malloc((sz)cap);
	if (!buf) unreachable("oom");

	usz pos = 0;
	buf[pos++] = '[';
	for (long i = 0; i < COUNT; i++)
	{
		if (i > 0) buf[pos++] = ',';
		pos = append_str(buf, pos, "{\"id\":");
		pos = append_i64(buf, pos, i);
		pos = append_str(buf, pos, (i % 3 != 0) ? ",\"active\":true,\"score\":" : ",\"active\":false,\"score\":");
		pos = append_i64(buf, pos, (i * 17) % 1000);
		buf[pos++] = '.';
		long frac = (i * 31) % 100;
		if (frac < 10) buf[pos++] = '0';
		pos = append_i64(buf, pos, frac);
		pos = append_str(buf, pos, ((i & 1) == 0) ? ",\"tags\":[\"alpha\"," : ",\"tags\":[\"gamma\",");
		pos = append_str(buf, pos, ((i & 2) == 0) ? "\"beta\"],\"meta\":{\"x\":" : "\"delta\"],\"meta\":{\"x\":");
		pos = append_i64(buf, pos, (i * 13) % 500);
		pos = append_str(buf, pos, ",\"y\":");
		pos = append_i64(buf, pos, -((i * 7) % 500));
		pos = append_str(buf, pos, "}}");
	}
	buf[pos++] = ']';

	Parser p = { .buf = buf, .len = pos };
	parse_value(&p);

	io::printfn("RESULT=%d:%d:%d:%d:%d", p.obj_count, p.str_bytes, p.int_sum, p.dec_sum, p.true_count);
	mem::free(buf);
	return 0;
}
