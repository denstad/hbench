import 'dart:typed_data';

void main() {
  const int limit = 100000000;
  const int maxK = (limit - 1) >> 1;
  final Uint8List bits = Uint8List((maxK >> 3) + 1);

  for (int k = 1; ; k++) {
    final int p = (k << 1) + 1;
    if (p * p > limit) break;
    if (((bits[k >> 3] >> (k & 7)) & 1) == 0) {
      int j = (p * p - 1) >> 1;
      while (j <= maxK) {
        bits[j >> 3] |= 1 << (j & 7);
        j += p;
      }
    }
  }

  int count = 1;
  int xsum = 2;
  for (int k = 1; k <= maxK; k++) {
    if (((bits[k >> 3] >> (k & 7)) & 1) == 0) {
      count++;
      xsum ^= (k << 1) + 1;
    }
  }

  print('RESULT=$count:$xsum');
}
