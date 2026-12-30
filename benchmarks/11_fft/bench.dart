import 'dart:math';
import 'dart:typed_data';

const int _fftN = 262144;
const int _fftPasses = 12;
const double _pi = 3.14159265358979323846;

void fftInplace(Float64List re, Float64List im, int n) {
  int j = 0;
  for (int i = 1; i < n; i++) {
    int bit = n >> 1;
    while ((j & bit) != 0) {
      j ^= bit;
      bit >>= 1;
    }
    j ^= bit;
    if (i < j) {
      final double tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      final double ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }

  for (int len = 2; len <= n; len <<= 1) {
    final int half = len >> 1;
    final double ang = -2.0 * _pi / len;
    final double wlenR = cos(ang);
    final double wlenI = sin(ang);
    for (int i = 0; i < n; i += len) {
      double wr = 1.0;
      double wi = 0.0;
      for (int k = 0; k < half; k++) {
        final int u = i + k;
        final int v = u + half;
        final double rv = re[v];
        final double iv = im[v];
        final double vr = rv * wr - iv * wi;
        final double vi = rv * wi + iv * wr;
        final double ur = re[u];
        final double ui = im[u];
        re[u] = ur + vr;
        im[u] = ui + vi;
        re[v] = ur - vr;
        im[v] = ui - vi;
        final double nwr = wr * wlenR - wi * wlenI;
        final double nwi = wr * wlenI + wi * wlenR;
        wr = nwr;
        wi = nwi;
      }
    }
  }
}

void main() {
  final Float64List re = Float64List(_fftN);
  final Float64List im = Float64List(_fftN);

  double sumR = 0.0;
  double sumI = 0.0;
  for (int p = 0; p < _fftPasses; p++) {
    for (int i = 0; i < _fftN; i++) {
      final int v1 = (i * 73 + p * 31 + 19) & 1023;
      final int v2 = (i * 19 + p * 97 + 7) & 1023;
      re[i] = (v1 - 512.0) / 512.0;
      im[i] = (v2 - 512.0) / 1024.0;
    }
    fftInplace(re, im, _fftN);
    for (int i = 0; i < _fftN; i += 17) {
      sumR += re[i];
      sumI += im[i];
    }
  }

  final int qr = (sumR * 100.0 + (sumR < 0.0 ? -0.5 : 0.5)).truncate();
  final int qi = (sumI * 100.0 + (sumI < 0.0 ? -0.5 : 0.5)).truncate();
  print('RESULT=$qr:$qi');
}
