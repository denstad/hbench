import 'dart:isolate';
import 'dart:typed_data';

const int _width = 4096;
const int _height = 4096;
const int _maxIter = 256;
const int _threads = 16;

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

(int, int, int) _worker(int tid) {
  const int rowBytes = _width >> 3;
  const int rowsPerWorker = _height ~/ _threads;
  final Uint8List localImg = Uint8List(rowsPerWorker * rowBytes);
  const double invW = 2.0 / _width;
  const double invH = 2.0 / _height;

  int inside = 0;
  int totalIters = 0;
  int xorHash = 0;
  int localRow = 0;

  for (int y = tid; y < _height; y += _threads) {
    final double ci = y * invH - 1.0;
    final int rowOff = localRow * rowBytes;
    localRow++;
    int byteAcc = 0;
    int rh = 0xCBF29CE484222325 ^ ((y + 1) * 0x9E3779B97F4A7C15);
    for (int x = 0; x < _width; x++) {
      final double cr = x * invW - 1.5;
      double zr = 0.0;
      double zi = 0.0;
      int iter = 0;
      while (iter < _maxIter) {
        final double zr2 = zr * zr;
        final double zi2 = zi * zi;
        if (zr2 + zi2 > 4.0) break;
        zi = 2.0 * zr * zi + ci;
        zr = zr2 - zi2 + cr;
        iter++;
      }
      totalIters += iter;
      byteAcc = (byteAcc << 1) & 0xFF;
      if (iter == _maxIter) {
        byteAcc |= 1;
        inside++;
      }
      if ((x & 7) == 7) {
        localImg[rowOff + (x >> 3)] = byteAcc;
        rh = (rh ^ byteAcc) * 1099511628211;
        byteAcc = 0;
      }
    }
    xorHash ^= rh;
  }

  return (inside, totalIters, xorHash);
}

Future<void> main() async {
  final List<(int, int, int)> results = await Future.wait<(int, int, int)>(
    List<Future<(int, int, int)>>.generate(
      _threads,
      (int tid) => Isolate.run(() => _worker(tid)),
    ),
  );

  int inside = 0;
  int iters = 0;
  int hash = 0;
  for (int i = 0; i < _threads; i++) {
    final (int wIn, int wIt, int wH) = results[i];
    inside += wIn;
    iters += wIt;
    hash ^= wH;
  }

  print('RESULT=$inside:$iters:${u64Str(hash)}');
}
