import 'dart:typed_data';

int mix64(int x) {
  x += 0x9E3779B97F4A7C15;
  x = (x ^ (x >>> 30)) * 0xBF58476D1CE4E5B9;
  x = (x ^ (x >>> 27)) * 0x94D049BB133111EB;
  return x ^ (x >>> 31);
}

class HashMap64 {
  Int64List keys;
  Int64List vals;
  Uint8List states;
  int cap;
  int count = 0;
  int used = 0;

  HashMap64(int initialCap)
      : cap = initialCap,
        keys = Int64List(initialCap),
        vals = Int64List(initialCap),
        states = Uint8List(initialCap);

  void _rehash(int newCap) {
    final Int64List ok = keys;
    final Int64List ov = vals;
    final Uint8List os = states;
    final int ocap = cap;
    keys = Int64List(newCap);
    vals = Int64List(newCap);
    states = Uint8List(newCap);
    cap = newCap;
    count = 0;
    used = 0;
    for (int i = 0; i < ocap; i++) {
      if (os[i] == 1) {
        put(ok[i], ov[i]);
      }
    }
  }

  void put(int key, int val) {
    if ((used + 1) * 10 >= cap * 7) {
      final int nextCap = (count * 2 < cap) ? cap : (cap * 2);
      _rehash(nextCap);
    }
    final int mask = cap - 1;
    int idx = mix64(key) & mask;
    int firstTomb = -1;
    for (;;) {
      final int st = states[idx];
      if (st == 0) {
        final int target = (firstTomb != -1) ? firstTomb : idx;
        if (firstTomb == -1) used++;
        keys[target] = key;
        vals[target] = val;
        states[target] = 1;
        count++;
        return;
      }
      if (st == 1 && keys[idx] == key) {
        vals[idx] = val;
        return;
      }
      if (st == 2 && firstTomb == -1) {
        firstTomb = idx;
      }
      idx = (idx + 1) & mask;
    }
  }

  int? get(int key) {
    final int mask = cap - 1;
    int idx = mix64(key) & mask;
    for (;;) {
      final int st = states[idx];
      if (st == 0) return null;
      if (st == 1 && keys[idx] == key) {
        return vals[idx];
      }
      idx = (idx + 1) & mask;
    }
  }

  bool del(int key) {
    final int mask = cap - 1;
    int idx = mix64(key) & mask;
    for (;;) {
      final int st = states[idx];
      if (st == 0) return false;
      if (st == 1 && keys[idx] == key) {
        states[idx] = 2;
        count--;
        return true;
      }
      idx = (idx + 1) & mask;
    }
  }
}

void main() {
  final HashMap64 m = HashMap64(16);

  for (int i = 0; i < 1500000; i++) {
    m.put(mix64(i + 1), i * 3 + 7);
  }
  for (int i = 0; i < 500000; i++) {
    m.del(mix64(i + 1));
  }
  for (int i = 1500000; i < 2000000; i++) {
    m.put(mix64(i + 1), i * 3 + 7);
  }

  int found = 0;
  int vsum = 0;
  for (int i = 0; i < 2000000; i++) {
    final int? v = m.get(mix64(i + 1));
    if (v != null) {
      found++;
      vsum += v;
    }
  }

  print('RESULT=${m.count}:$found:$vsum');
}
