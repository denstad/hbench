import 'dart:isolate';
import 'dart:typed_data';

final Uint32List _iv = Uint32List.fromList(<int>[
  0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
  0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
]);

const int _flagChunkStart = 1;
const int _flagChunkEnd = 2;
const int _flagParent = 4;
const int _flagRoot = 8;

const int _threads = 16;
const int _chunkBytes = 4 * 1024 * 1024;
const int _numTasks = 64;

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

int _rotr32(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xFFFFFFFF;

void _blake3Compress(
  Uint32List cv,
  Uint32List words,
  int counter,
  int blockLen,
  int flags,
  Uint32List out,
) {
  int s0 = cv[0];
  int s1 = cv[1];
  int s2 = cv[2];
  int s3 = cv[3];
  int s4 = cv[4];
  int s5 = cv[5];
  int s6 = cv[6];
  int s7 = cv[7];
  int s8 = 0x6A09E667;
  int s9 = 0xBB67AE85;
  int s10 = 0x3C6EF372;
  int s11 = 0xA54FF53A;
  int s12 = counter & 0xFFFFFFFF;
  int s13 = (counter >>> 32) & 0xFFFFFFFF;
  int s14 = blockLen;
  int s15 = flags;

  int m0 = words[0];
  int m1 = words[1];
  int m2 = words[2];
  int m3 = words[3];
  int m4 = words[4];
  int m5 = words[5];
  int m6 = words[6];
  int m7 = words[7];
  int m8 = words[8];
  int m9 = words[9];
  int m10 = words[10];
  int m11 = words[11];
  int m12 = words[12];
  int m13 = words[13];
  int m14 = words[14];
  int m15 = words[15];

  for (int r = 0; r < 7; r++) {
    s0 = (s0 + s4 + m0) & 0xFFFFFFFF;
    s12 = _rotr32(s12 ^ s0, 16);
    s8 = (s8 + s12) & 0xFFFFFFFF;
    s4 = _rotr32(s4 ^ s8, 12);
    s0 = (s0 + s4 + m1) & 0xFFFFFFFF;
    s12 = _rotr32(s12 ^ s0, 8);
    s8 = (s8 + s12) & 0xFFFFFFFF;
    s4 = _rotr32(s4 ^ s8, 7);

    s1 = (s1 + s5 + m2) & 0xFFFFFFFF;
    s13 = _rotr32(s13 ^ s1, 16);
    s9 = (s9 + s13) & 0xFFFFFFFF;
    s5 = _rotr32(s5 ^ s9, 12);
    s1 = (s1 + s5 + m3) & 0xFFFFFFFF;
    s13 = _rotr32(s13 ^ s1, 8);
    s9 = (s9 + s13) & 0xFFFFFFFF;
    s5 = _rotr32(s5 ^ s9, 7);

    s2 = (s2 + s6 + m4) & 0xFFFFFFFF;
    s14 = _rotr32(s14 ^ s2, 16);
    s10 = (s10 + s14) & 0xFFFFFFFF;
    s6 = _rotr32(s6 ^ s10, 12);
    s2 = (s2 + s6 + m5) & 0xFFFFFFFF;
    s14 = _rotr32(s14 ^ s2, 8);
    s10 = (s10 + s14) & 0xFFFFFFFF;
    s6 = _rotr32(s6 ^ s10, 7);

    s3 = (s3 + s7 + m6) & 0xFFFFFFFF;
    s15 = _rotr32(s15 ^ s3, 16);
    s11 = (s11 + s15) & 0xFFFFFFFF;
    s7 = _rotr32(s7 ^ s11, 12);
    s3 = (s3 + s7 + m7) & 0xFFFFFFFF;
    s15 = _rotr32(s15 ^ s3, 8);
    s11 = (s11 + s15) & 0xFFFFFFFF;
    s7 = _rotr32(s7 ^ s11, 7);

    s0 = (s0 + s5 + m8) & 0xFFFFFFFF;
    s15 = _rotr32(s15 ^ s0, 16);
    s10 = (s10 + s15) & 0xFFFFFFFF;
    s5 = _rotr32(s5 ^ s10, 12);
    s0 = (s0 + s5 + m9) & 0xFFFFFFFF;
    s15 = _rotr32(s15 ^ s0, 8);
    s10 = (s10 + s15) & 0xFFFFFFFF;
    s5 = _rotr32(s5 ^ s10, 7);

    s1 = (s1 + s6 + m10) & 0xFFFFFFFF;
    s12 = _rotr32(s12 ^ s1, 16);
    s11 = (s11 + s12) & 0xFFFFFFFF;
    s6 = _rotr32(s6 ^ s11, 12);
    s1 = (s1 + s6 + m11) & 0xFFFFFFFF;
    s12 = _rotr32(s12 ^ s1, 8);
    s11 = (s11 + s12) & 0xFFFFFFFF;
    s6 = _rotr32(s6 ^ s11, 7);

    s2 = (s2 + s7 + m12) & 0xFFFFFFFF;
    s13 = _rotr32(s13 ^ s2, 16);
    s8 = (s8 + s13) & 0xFFFFFFFF;
    s7 = _rotr32(s7 ^ s8, 12);
    s2 = (s2 + s7 + m13) & 0xFFFFFFFF;
    s13 = _rotr32(s13 ^ s2, 8);
    s8 = (s8 + s13) & 0xFFFFFFFF;
    s7 = _rotr32(s7 ^ s8, 7);

    s3 = (s3 + s4 + m14) & 0xFFFFFFFF;
    s14 = _rotr32(s14 ^ s3, 16);
    s9 = (s9 + s14) & 0xFFFFFFFF;
    s4 = _rotr32(s4 ^ s9, 12);
    s3 = (s3 + s4 + m15) & 0xFFFFFFFF;
    s14 = _rotr32(s14 ^ s3, 8);
    s9 = (s9 + s14) & 0xFFFFFFFF;
    s4 = _rotr32(s4 ^ s9, 7);

    if (r < 6) {
      final int t0 = m2;
      final int t1 = m6;
      final int t2 = m3;
      final int t3 = m10;
      final int t4 = m7;
      final int t5 = m0;
      final int t6 = m4;
      final int t7 = m13;
      final int t8 = m1;
      final int t9 = m11;
      final int t10 = m12;
      final int t11 = m5;
      final int t12 = m9;
      final int t13 = m14;
      final int t14 = m15;
      final int t15 = m8;
      m0 = t0;
      m1 = t1;
      m2 = t2;
      m3 = t3;
      m4 = t4;
      m5 = t5;
      m6 = t6;
      m7 = t7;
      m8 = t8;
      m9 = t9;
      m10 = t10;
      m11 = t11;
      m12 = t12;
      m13 = t13;
      m14 = t14;
      m15 = t15;
    }
  }

  out[0] = s0 ^ s8;
  out[1] = s1 ^ s9;
  out[2] = s2 ^ s10;
  out[3] = s3 ^ s11;
  out[4] = s4 ^ s12;
  out[5] = s5 ^ s13;
  out[6] = s6 ^ s14;
  out[7] = s7 ^ s15;
}

void _hashChunk1024(
  Uint8List buf,
  int off,
  int chunkCounter,
  Uint32List outCv,
  Uint32List words,
  Uint32List out,
) {
  for (int i = 0; i < 8; i++) {
    outCv[i] = _iv[i];
  }
  for (int b = 0; b < 16; b++) {
    final int bp = off + (b << 6);
    for (int i = 0; i < 16; i++) {
      final int p = bp + (i << 2);
      words[i] = buf[p] | (buf[p + 1] << 8) | (buf[p + 2] << 16) | (buf[p + 3] << 24);
    }
    int fl = 0;
    if (b == 0) fl |= _flagChunkStart;
    if (b == 15) fl |= _flagChunkEnd;
    _blake3Compress(outCv, words, chunkCounter, 64, fl, out);
    for (int i = 0; i < 8; i++) {
      outCv[i] = out[i];
    }
  }
}

Uint8List _worker(int tid, Uint8List buf) {
  const int tasksPerWorker = _numTasks ~/ _threads;
  final Uint8List digests = Uint8List(tasksPerWorker * 32);
  final Uint32List cvStack = Uint32List(32 * 8);
  final Uint32List newCv = Uint32List(8);
  final Uint32List words = Uint32List(16);
  final Uint32List out = Uint32List(8);

  int slot = 0;
  for (int taskId = tid; taskId < _numTasks; taskId += _threads) {
    int stackLen = 0;
    int localChunks = 0;
    final int baseCounter = taskId * 4096;

    for (int off = 0; off < _chunkBytes; off += 1024) {
      _hashChunk1024(buf, off, baseCounter + localChunks, newCv, words, out);
      localChunks++;
      int totalChunks = localChunks;
      while ((totalChunks & 1) == 0) {
        stackLen--;
        final int base = stackLen * 8;
        for (int i = 0; i < 8; i++) {
          words[i] = cvStack[base + i];
          words[8 + i] = newCv[i];
        }
        int fl = _flagParent;
        if (totalChunks == 4096 && stackLen == 0) fl |= _flagRoot;
        _blake3Compress(_iv, words, 0, 64, fl, out);
        for (int i = 0; i < 8; i++) {
          newCv[i] = out[i];
        }
        totalChunks >>= 1;
      }
      final int base = stackLen * 8;
      for (int i = 0; i < 8; i++) {
        cvStack[base + i] = newCv[i];
      }
      stackLen++;
    }

    final int dstOff = slot * 32;
    slot++;
    for (int i = 0; i < 8; i++) {
      final int word = cvStack[i];
      digests[dstOff + i * 4] = word & 0xFF;
      digests[dstOff + i * 4 + 1] = (word >>> 8) & 0xFF;
      digests[dstOff + i * 4 + 2] = (word >>> 16) & 0xFF;
      digests[dstOff + i * 4 + 3] = (word >>> 24) & 0xFF;
    }
  }

  return digests;
}

Future<void> main() async {
  final Uint8List buf = Uint8List(_chunkBytes);
  for (int i = 0; i < _chunkBytes; i++) {
    buf[i] = ((i * 31 + 17) ^ (i >> 7)) & 0xFF;
  }

  final List<Uint8List> results = await Future.wait<Uint8List>(
    List<Future<Uint8List>>.generate(
      _threads,
      (int tid) => Isolate.run(() => _worker(tid, buf)),
    ),
  );

  final Uint8List xorD = Uint8List(32);
  int fnv = 0xCBF29CE484222325;
  for (int t = 0; t < _numTasks; t++) {
    final Uint8List wDigests = results[t & 15];
    final int off = (t >> 4) * 32;
    for (int k = 0; k < 32; k++) {
      final int b = wDigests[off + k];
      xorD[k] ^= b;
      fnv = (fnv ^ b) * 1099511628211;
    }
  }

  final StringBuffer sb = StringBuffer('RESULT=');
  for (int k = 0; k < 32; k++) {
    sb.write(xorD[k].toRadixString(16).padLeft(2, '0'));
  }
  sb.write(':${u64Str(fnv)}');
  print(sb.toString());
}
