import 'dart:typed_data';

const int _signBit = 0x8000000000000000;

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

void insertionSort(Int64List a, int lo, int hi) {
  for (int i = lo + 1; i <= hi; i++) {
    final int key = a[i];
    final int keyU = key ^ _signBit;
    int j = i;
    while (j > lo && (a[j - 1] ^ _signBit) > keyU) {
      a[j] = a[j - 1];
      j--;
    }
    a[j] = key;
  }
}

void quicksort(Int64List a, int n) {
  if (n <= 1) return;
  final Int32List stackLo = Int32List(128);
  final Int32List stackHi = Int32List(128);
  int sp = 0;
  stackLo[sp] = 0;
  stackHi[sp] = n - 1;
  sp++;

  while (sp > 0) {
    sp--;
    int lo = stackLo[sp];
    int hi = stackHi[sp];

    while (hi > lo) {
      if (hi - lo <= 16) {
        insertionSort(a, lo, hi);
        break;
      }
      final int mid = lo + ((hi - lo) >> 1);
      if ((a[mid] ^ _signBit) < (a[lo] ^ _signBit)) {
        final int t = a[lo];
        a[lo] = a[mid];
        a[mid] = t;
      }
      if ((a[hi] ^ _signBit) < (a[lo] ^ _signBit)) {
        final int t = a[lo];
        a[lo] = a[hi];
        a[hi] = t;
      }
      if ((a[hi] ^ _signBit) < (a[mid] ^ _signBit)) {
        final int t = a[mid];
        a[mid] = a[hi];
        a[hi] = t;
      }
      final int pivotU = a[mid] ^ _signBit;

      int i = lo;
      int j = hi;
      for (;;) {
        while ((a[i] ^ _signBit) < pivotU) i++;
        while ((a[j] ^ _signBit) > pivotU) j--;
        if (i >= j) break;
        final int t = a[i];
        a[i] = a[j];
        a[j] = t;
        i++;
        j--;
      }

      if (j - lo < hi - (j + 1)) {
        if (j + 1 < hi) {
          stackLo[sp] = j + 1;
          stackHi[sp] = hi;
          sp++;
        }
        hi = j;
      } else {
        if (lo < j) {
          stackLo[sp] = lo;
          stackHi[sp] = j;
          sp++;
        }
        lo = j + 1;
      }
    }
  }
}

void main() {
  const int n = 2000000;
  final Int64List a = Int64List(n);

  int s = 0x123456789ABCDEF0;
  for (int i = 0; i < n; i++) {
    s += 0x9E3779B97F4A7C15;
    int z = s;
    z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
    z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
    a[i] = z ^ (z >>> 31);
  }

  quicksort(a, n);

  int ok = 1;
  for (int i = 1; i < n; i++) {
    if ((a[i - 1] ^ _signBit) > (a[i] ^ _signBit)) {
      ok = 0;
      break;
    }
  }

  print(
    'RESULT=$ok:${u64Str(a[0])}:${u64Str(a[n >> 1])}:${u64Str(a[n - 1])}',
  );
}
