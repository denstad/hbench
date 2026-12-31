module bench;
import std::io;

const uint[64] K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
};

fn uint rotr32(uint x, uint n) @inline => (x >> n) | (x << (32 - n));

struct Sha256
{
	uint[8] h;
	char[64] buf;
	usz buf_len;
	ulong total_len;
}

fn void sha256_init(Sha256* s)
{
	s.h = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	};
	s.buf_len = 0;
	s.total_len = 0;
}

fn void sha256_compress(Sha256* s, char* blk)
{
	uint[64] w;
	for (int i = 0; i < 16; i++)
	{
		w[i] = ((uint)blk[i * 4] << 24) | ((uint)blk[i * 4 + 1] << 16) |
		       ((uint)blk[i * 4 + 2] << 8) | (uint)blk[i * 4 + 3];
	}
	for (int i = 16; i < 64; i++)
	{
		uint s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
		uint s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
		w[i] = w[i - 16] + s0 + w[i - 7] + s1;
	}

	uint a = s.h[0];
	uint b = s.h[1];
	uint c = s.h[2];
	uint d = s.h[3];
	uint e = s.h[4];
	uint f = s.h[5];
	uint g = s.h[6];
	uint h = s.h[7];

	for (int i = 0; i < 64; i++)
	{
		uint s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
		uint ch = (e & f) ^ ((~e) & g);
		uint t1 = h + s1 + ch + K[i] + w[i];
		uint s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
		uint maj = (a & b) ^ (a & c) ^ (b & c);
		uint t2 = s0 + maj;
		h = g;
		g = f;
		f = e;
		e = d + t1;
		d = c;
		c = b;
		b = a;
		a = t1 + t2;
	}

	s.h[0] += a;
	s.h[1] += b;
	s.h[2] += c;
	s.h[3] += d;
	s.h[4] += e;
	s.h[5] += f;
	s.h[6] += g;
	s.h[7] += h;
}

fn void sha256_update(Sha256* s, char* data, usz len)
{
	s.total_len += (ulong)len;
	usz off = 0;
	if (s.buf_len > 0)
	{
		usz need = 64 - s.buf_len;
		usz take = len < need ? len : need;
		mem::copy(&s.buf[s.buf_len], data, (sz)take);
		s.buf_len += take;
		off += take;
		if (s.buf_len == 64)
		{
			sha256_compress(s, &s.buf[0]);
			s.buf_len = 0;
		}
	}
	while (off + 64 <= len)
	{
		sha256_compress(s, data + off);
		off += 64;
	}
	if (off < len)
	{
		usz rem = len - off;
		mem::copy(&s.buf[s.buf_len], data + off, (sz)rem);
		s.buf_len += rem;
	}
}

fn void sha256_finish(Sha256* s, char* out)
{
	ulong bits = s.total_len * 8UL;
	s.buf[s.buf_len++] = 0x80;
	if (s.buf_len > 56)
	{
		while (s.buf_len < 64) s.buf[s.buf_len++] = 0;
		sha256_compress(s, &s.buf[0]);
		s.buf_len = 0;
	}
	while (s.buf_len < 56) s.buf[s.buf_len++] = 0;
	for (int i = 0; i < 8; i++)
	{
		s.buf[56 + i] = (char)((bits >> (56 - i * 8)) & 0xFF);
	}
	sha256_compress(s, &s.buf[0]);
	for (int i = 0; i < 8; i++)
	{
		out[i * 4] = (char)(s.h[i] >> 24);
		out[i * 4 + 1] = (char)(s.h[i] >> 16);
		out[i * 4 + 2] = (char)(s.h[i] >> 8);
		out[i * 4 + 3] = (char)(s.h[i]);
	}
}

fn int main()
{
	const usz CHUNK_LEN = 1048576;
	char* chunk = mem::malloc((sz)CHUNK_LEN);
	if (!chunk) unreachable("oom");
	for (usz i = 0; i < CHUNK_LEN; i++)
	{
		chunk[i] = (char)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
	}

	Sha256 st;
	sha256_init(&st);
	for (int r = 0; r < 128; r++)
	{
		sha256_update(&st, chunk, CHUNK_LEN);
	}
	char[32] digest;
	sha256_finish(&st, &digest[0]);
	mem::free(chunk);

	io::print("RESULT=");
	for (int i = 0; i < 32; i++)
	{
		io::printf("%02x", digest[i]);
	}
	io::printn("");
	return 0;
}
