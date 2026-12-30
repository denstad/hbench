import 'dart:typed_data';

void main() {
  const int n = 512;
  const int nn = n * n;
  final Float64List a = Float64List(nn);
  final Float64List b = Float64List(nn);
  final Float64List c = Float64List(nn);

  for (int i = 0; i < n; i++) {
    final int row = i * n;
    for (int j = 0; j < n; j++) {
      a[row + j] = (((i * 131 + j * 17) & 1023) - 512.0) / 512.0;
      b[row + j] = (((i * 37 + j * 97) & 1023) - 512.0) / 512.0;
    }
  }

  for (int i = 0; i < n; i++) {
    final int ciOff = i * n;
    for (int k = 0; k < n; k++) {
      final double aik = a[ciOff + k];
      final int bkOff = k * n;
      for (int j = 0; j < n; j++) {
        c[ciOff + j] += aik * b[bkOff + j];
      }
    }
  }

  double trace = 0.0;
  for (int i = 0; i < n; i++) {
    trace += c[i * n + i];
  }
  double sample = 0.0;
  for (int idx = 0; idx < nn; idx += 7) {
    sample += c[idx];
  }

  final int tr = (trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5)).truncate();
  final int sp = (sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5)).truncate();
  print('RESULT=$tr:$sp');
}
