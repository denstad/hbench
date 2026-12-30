import 'dart:typed_data';

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

void main() {
  const int w = 2048;
  const int h = 2048;
  const int maxIter = 256;
  const int rowBytes = w >> 3;
  const int total = rowBytes * h;
  final Uint8List img = Uint8List(total);

  int inside = 0;
  const double invW = 2.0 / w;
  const double invH = 2.0 / h;

  for (int y = 0; y < h; y++) {
    final double ci = y * invH - 1.0;
    final int rowOff = y * rowBytes;
    int byteAcc = 0;
    for (int x = 0; x < w; x++) {
      final double cr = x * invW - 1.5;
      double zr = 0.0;
      double zi = 0.0;
      int iter = 0;
      while (iter < maxIter) {
        final double zr2 = zr * zr;
        final double zi2 = zi * zi;
        if (zr2 + zi2 > 4.0) break;
        zi = 2.0 * zr * zi + ci;
        zr = zr2 - zi2 + cr;
        iter++;
      }
      byteAcc = (byteAcc << 1) & 0xFF;
      if (iter == maxIter) {
        byteAcc |= 1;
        inside++;
      }
      if ((x & 7) == 7) {
        img[rowOff + (x >> 3)] = byteAcc;
        byteAcc = 0;
      }
    }
  }

  int hash = 0xCBF29CE484222325;
  for (int i = 0; i < total; i++) {
    hash = (hash ^ img[i]) * 1099511628211;
  }

  print('RESULT=$inside:${u64Str(hash)}');
}
