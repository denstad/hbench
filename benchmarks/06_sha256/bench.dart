import 'dart:typed_data';

final Uint32List _k = Uint32List.fromList(<int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
  0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
  0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
  0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
  0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
  0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

int _rotr32(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xFFFFFFFF;

class Sha256 {
  final Uint32List h = Uint32List(8);
  final Uint8List buf = Uint8List(64);
  final Uint32List w = Uint32List(64);
  int bufLen = 0;
  int totalLen = 0;

  Sha256() {
    h[0] = 0x6a09e667;
    h[1] = 0xbb67ae85;
    h[2] = 0x3c6ef372;
    h[3] = 0xa54ff53a;
    h[4] = 0x510e527f;
    h[5] = 0x9b05688c;
    h[6] = 0x1f83d9ab;
    h[7] = 0x5be0cd19;
  }

  void _compress(Uint8List blk, int off) {
    final Uint32List w = this.w;
    final Uint32List k = _k;
    for (int i = 0; i < 16; i++) {
      final int p = off + (i << 2);
      w[i] = (blk[p] << 24) |
          (blk[p + 1] << 16) |
          (blk[p + 2] << 8) |
          blk[p + 3];
    }
    for (int i = 16; i < 64; i++) {
      final int w15 = w[i - 15];
      final int w2 = w[i - 2];
      final int s0 = _rotr32(w15, 7) ^ _rotr32(w15, 18) ^ (w15 >>> 3);
      final int s1 = _rotr32(w2, 17) ^ _rotr32(w2, 19) ^ (w2 >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
    }

    int a = h[0];
    int b = h[1];
    int c = h[2];
    int d = h[3];
    int e = h[4];
    int f = h[5];
    int g = h[6];
    int hv = h[7];

    for (int i = 0; i < 64; i++) {
      final int s1 = _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
      final int ch = (e & f) ^ ((~e & 0xFFFFFFFF) & g);
      final int t1 = (hv + s1 + ch + k[i] + w[i]) & 0xFFFFFFFF;
      final int s0 = _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int t2 = (s0 + maj) & 0xFFFFFFFF;
      hv = g;
      g = f;
      f = e;
      e = (d + t1) & 0xFFFFFFFF;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xFFFFFFFF;
    }

    h[0] = (h[0] + a) & 0xFFFFFFFF;
    h[1] = (h[1] + b) & 0xFFFFFFFF;
    h[2] = (h[2] + c) & 0xFFFFFFFF;
    h[3] = (h[3] + d) & 0xFFFFFFFF;
    h[4] = (h[4] + e) & 0xFFFFFFFF;
    h[5] = (h[5] + f) & 0xFFFFFFFF;
    h[6] = (h[6] + g) & 0xFFFFFFFF;
    h[7] = (h[7] + hv) & 0xFFFFFFFF;
  }

  void update(Uint8List data, int len) {
    totalLen += len;
    int off = 0;
    if (bufLen > 0) {
      final int need = 64 - bufLen;
      final int take = len < need ? len : need;
      buf.setRange(bufLen, bufLen + take, data, 0);
      bufLen += take;
      off += take;
      if (bufLen == 64) {
        _compress(buf, 0);
        bufLen = 0;
      }
    }
    while (off + 64 <= len) {
      _compress(data, off);
      off += 64;
    }
    if (off < len) {
      final int rem = len - off;
      buf.setRange(bufLen, bufLen + rem, data, off);
      bufLen += rem;
    }
  }

  Uint8List finish() {
    final int bits = totalLen * 8;
    buf[bufLen++] = 0x80;
    if (bufLen > 56) {
      while (bufLen < 64) {
        buf[bufLen++] = 0;
      }
      _compress(buf, 0);
      bufLen = 0;
    }
    while (bufLen < 56) {
      buf[bufLen++] = 0;
    }
    for (int i = 0; i < 8; i++) {
      buf[56 + i] = (bits >>> (56 - i * 8)) & 0xFF;
    }
    _compress(buf, 0);
    final Uint8List out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      final int v = h[i];
      out[i * 4] = (v >>> 24) & 0xFF;
      out[i * 4 + 1] = (v >>> 16) & 0xFF;
      out[i * 4 + 2] = (v >>> 8) & 0xFF;
      out[i * 4 + 3] = v & 0xFF;
    }
    return out;
  }
}

void main() {
  const int chunkLen = 1048576;
  final Uint8List chunk = Uint8List(chunkLen);
  for (int i = 0; i < chunkLen; i++) {
    chunk[i] = ((i * 31 + 17) ^ (i >> 7)) & 0xFF;
  }

  final Sha256 st = Sha256();
  for (int r = 0; r < 128; r++) {
    st.update(chunk, chunkLen);
  }
  final Uint8List digest = st.finish();

  final StringBuffer sb = StringBuffer('RESULT=');
  for (int i = 0; i < 32; i++) {
    sb.write(digest[i].toRadixString(16).padLeft(2, '0'));
  }
  print(sb.toString());
}
