import 'dart:typed_data';

const int _corpusLen = 16 * 1024 * 1024;
const int _hashSize = 65536;
const int _maxDist = 32767;
const int _maxMatch = 131;

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

int _loadU32Le(Uint8List p, int off) =>
    p[off] | (p[off + 1] << 8) | (p[off + 2] << 16) | (p[off + 3] << 24);

int _hash4(int v) => ((v * 2654435761) & 0xFFFFFFFF) >>> 16;

int lz77Compress(Uint8List src, int n, Uint8List dst) {
  final Uint32List ht = Uint32List(_hashSize);
  ht.fillRange(0, _hashSize, 0xFFFFFFFF);

  int ip = 0;
  int op = 0;
  int litStart = 0;

  while (ip + 4 <= n) {
    final int h = _hash4(_loadU32Le(src, ip));
    final int cand = ht[h];
    ht[h] = ip;

    int bestLen = 0;
    int bestDist = 0;
    if (cand != 0xFFFFFFFF && ip > cand && (ip - cand) <= _maxDist) {
      final int dist = ip - cand;
      int maxL = n - ip;
      if (maxL > _maxMatch) maxL = _maxMatch;
      int mlen = 0;
      while (mlen < maxL && src[cand + mlen] == src[ip + mlen]) {
        mlen++;
      }
      if (mlen >= 4) {
        bestLen = mlen;
        bestDist = dist;
      }
    }

    if (bestLen >= 4) {
      while (litStart < ip) {
        int chunk = ip - litStart;
        if (chunk > 128) chunk = 128;
        dst[op++] = chunk - 1;
        dst.setRange(op, op + chunk, src, litStart);
        op += chunk;
        litStart += chunk;
      }
      dst[op++] = 128 + (bestLen - 4);
      dst[op++] = bestDist & 0xFF;
      dst[op++] = (bestDist >> 8) & 0xFF;

      final int nextIp = ip + bestLen;
      int cur = ip + 1;
      while (cur < nextIp && cur + 4 <= n) {
        ht[_hash4(_loadU32Le(src, cur))] = cur;
        cur++;
      }
      ip = nextIp;
      litStart = ip;
    } else {
      ip++;
    }
  }

  while (litStart < n) {
    int chunk = n - litStart;
    if (chunk > 128) chunk = 128;
    dst[op++] = chunk - 1;
    dst.setRange(op, op + chunk, src, litStart);
    op += chunk;
    litStart += chunk;
  }

  return op;
}

int lz77Decompress(Uint8List src, int compLen, Uint8List dst) {
  int ip = 0;
  int op = 0;
  while (ip < compLen) {
    final int tag = src[ip++];
    if (tag < 128) {
      final int len = tag + 1;
      dst.setRange(op, op + len, src, ip);
      ip += len;
      op += len;
    } else {
      final int len = (tag - 128) + 4;
      final int dist = src[ip] | (src[ip + 1] << 8);
      ip += 2;
      final int matchPos = op - dist;
      for (int k = 0; k < len; k++) {
        dst[op + k] = dst[matchPos + k];
      }
      op += len;
    }
  }
  return op;
}

void main() {
  final Uint8List src = Uint8List(_corpusLen);
  final Uint8List comp = Uint8List(_corpusLen + (_corpusLen >> 5) + 64);
  final Uint8List dec = Uint8List(_corpusLen);

  final Uint8List phrase = Uint8List.fromList(
    'GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n'
        .codeUnits,
  );
  final int plen = phrase.length;

  int rng = 0x123456789ABCDEF0;
  int pos = 0;
  while (pos < _corpusLen) {
    rng += 0x9E3779B97F4A7C15;
    int z = rng;
    z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
    z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
    z = z ^ (z >>> 31);
    if ((z & 3) != 0) {
      int take = _corpusLen - pos;
      if (take > plen) take = plen;
      src.setRange(pos, pos + take, phrase, 0);
      if (take > 12) src[pos + 11] = 48 + ((z >>> 4) & 7);
      pos += take;
    } else {
      int run = 8 + ((z >>> 8) & 15);
      if (run > _corpusLen - pos) run = _corpusLen - pos;
      for (int k = 0; k < run; k++) {
        src[pos + k] = ((z >>> ((k & 7) * 8)) ^ (pos + k)) & 0xFF;
      }
      pos += run;
    }
  }

  final int compLen = lz77Compress(src, _corpusLen, comp);
  final int decLen = lz77Decompress(comp, compLen, dec);
  if (decLen != _corpusLen) throw StateError('length mismatch');
  for (int i = 0; i < _corpusLen; i++) {
    if (src[i] != dec[i]) throw StateError('data mismatch');
  }

  int h = 0xCBF29CE484222325;
  for (int i = 0; i < _corpusLen; i++) {
    h = (h ^ dec[i]) * 1099511628211;
  }

  print('RESULT=$compLen:${u64Str(h)}');
}
