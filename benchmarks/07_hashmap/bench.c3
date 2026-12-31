module bench;
import std::io;

struct HashMap
{
	ulong* keys;
	ulong* vals;
	char* states;
	usz cap;
	usz count;
	usz used;
}

fn ulong mix64(ulong x) @inline
{
	x += 0x9E3779B97F4A7C15UL;
	x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9UL;
	x = (x ^ (x >> 27)) * 0x94D049BB133111EBUL;
	return x ^ (x >> 31);
}

fn void hm_alloc(HashMap* m, usz cap)
{
	m.keys = mem::malloc((sz)(cap * ulong::size));
	m.vals = mem::malloc((sz)(cap * ulong::size));
	m.states = mem::calloc((sz)cap);
	if (!m.keys || !m.vals || !m.states) unreachable("oom");
	m.cap = cap;
	m.count = 0;
	m.used = 0;
}

fn void hm_rehash(HashMap* m, usz new_cap)
{
	ulong* ok = m.keys;
	ulong* ov = m.vals;
	char* os = m.states;
	usz ocap = m.cap;
	hm_alloc(m, new_cap);
	for (usz i = 0; i < ocap; i++)
	{
		if (os[i] == 1)
		{
			hm_put(m, ok[i], ov[i]);
		}
	}
	mem::free(ok);
	mem::free(ov);
	mem::free(os);
}

fn void hm_put(HashMap* m, ulong key, ulong val)
{
	if ((m.used + 1) * 10 >= m.cap * 7)
	{
		usz next_cap = (m.count * 2 < m.cap) ? m.cap : (m.cap * 2);
		hm_rehash(m, next_cap);
	}
	usz mask = m.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	usz first_tomb = usz::max;
	while (true)
	{
		char st = m.states[idx];
		if (st == 0)
		{
			usz target = (first_tomb != usz::max) ? first_tomb : idx;
			if (first_tomb == usz::max) m.used++;
			m.keys[target] = key;
			m.vals[target] = val;
			m.states[target] = 1;
			m.count++;
			return;
		}
		if (st == 1 && m.keys[idx] == key)
		{
			m.vals[idx] = val;
			return;
		}
		if (st == 2 && first_tomb == usz::max)
		{
			first_tomb = idx;
		}
		idx = (idx + 1) & mask;
	}
}

fn bool hm_get(HashMap* m, ulong key, ulong* out)
{
	usz mask = m.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	while (true)
	{
		char st = m.states[idx];
		if (st == 0) return false;
		if (st == 1 && m.keys[idx] == key)
		{
			*out = m.vals[idx];
			return true;
		}
		idx = (idx + 1) & mask;
	}
}

fn bool hm_del(HashMap* m, ulong key)
{
	usz mask = m.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	while (true)
	{
		char st = m.states[idx];
		if (st == 0) return false;
		if (st == 1 && m.keys[idx] == key)
		{
			m.states[idx] = 2;
			m.count--;
			return true;
		}
		idx = (idx + 1) & mask;
	}
}

fn int main()
{
	HashMap m;
	hm_alloc(&m, 16);

	for (ulong i = 0; i < 1500000UL; i++)
	{
		hm_put(&m, mix64(i + 1UL), i * 3UL + 7UL);
	}
	for (ulong i = 0; i < 500000UL; i++)
	{
		hm_del(&m, mix64(i + 1UL));
	}
	for (ulong i = 1500000UL; i < 2000000UL; i++)
	{
		hm_put(&m, mix64(i + 1UL), i * 3UL + 7UL);
	}

	ulong found = 0;
	ulong vsum = 0;
	for (ulong i = 0; i < 2000000UL; i++)
	{
		ulong v = 0;
		if (hm_get(&m, mix64(i + 1UL), &v))
		{
			found++;
			vsum += v;
		}
	}

	io::printfn("RESULT=%d:%d:%d", m.count, found, vsum);
	mem::free(m.keys);
	mem::free(m.vals);
	mem::free(m.states);
	return 0;
}
