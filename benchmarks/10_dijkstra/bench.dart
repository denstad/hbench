import 'dart:typed_data';

const int _numNodes = 200000;
const int _deg = 6;
const int _numEdges = _numNodes * _deg;
const int _infDist = 0x3FFFFFFFFFFFFFFF;

int _umod(int x, int m) {
  if (x >= 0) return x % m;
  final int r = (((x >>> 1) % m) << 1) + (x & 1);
  return r >= m ? r - m : r;
}

class _MinHeap {
  Int64List dists = Int64List(1024);
  Uint32List nodes = Uint32List(1024);
  int len = 0;

  void push(int dist, int node) {
    if (len == dists.length) {
      final int ncap = dists.length << 1;
      final Int64List nd = Int64List(ncap);
      final Uint32List nn = Uint32List(ncap);
      nd.setRange(0, len, dists);
      nn.setRange(0, len, nodes);
      dists = nd;
      nodes = nn;
    }
    int i = len++;
    final Int64List d = dists;
    final Uint32List nds = nodes;
    while (i > 0) {
      final int p = (i - 1) >> 1;
      if (d[p] <= dist) break;
      d[i] = d[p];
      nds[i] = nds[p];
      i = p;
    }
    d[i] = dist;
    nds[i] = node;
  }

  int popDist = 0;
  int popNode = 0;

  void pop() {
    final Int64List d = dists;
    final Uint32List nds = nodes;
    popDist = d[0];
    popNode = nds[0];
    final int n = --len;
    if (n > 0) {
      final int lastD = d[n];
      final int lastN = nds[n];
      int i = 0;
      for (;;) {
        final int l = (i << 1) + 1;
        if (l >= n) break;
        final int r = l + 1;
        final int c = (r < n && d[r] < d[l]) ? r : l;
        if (lastD <= d[c]) break;
        d[i] = d[c];
        nds[i] = nds[c];
        i = c;
      }
      d[i] = lastD;
      nds[i] = lastN;
    }
  }
}

void main() {
  final Uint32List to = Uint32List(_numEdges);
  final Uint32List wt = Uint32List(_numEdges);
  final Int64List dist = Int64List(_numNodes);

  int rng = 0x123456789ABCDEF0;
  int nextRng() {
    rng += 0x9E3779B97F4A7C15;
    int z = rng;
    z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
    z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
    return z ^ (z >>> 31);
  }

  for (int u = 0; u < _numNodes; u++) {
    final int base = u * _deg;
    to[base] = (u + 1 < _numNodes) ? (u + 1) : 0;
    wt[base] = _umod(nextRng(), 997) + 1;
    for (int k = 1; k < _deg; k++) {
      final int r1 = nextRng();
      final int r2 = nextRng();
      to[base + k] = _umod(r1, _numNodes);
      wt[base + k] = _umod(r2, 997) + 1;
    }
  }

  final _MinHeap heap = _MinHeap();
  int checksum = 0;
  int maxDist = 0;

  for (int src = 0; src < 3; src++) {
    for (int i = 0; i < _numNodes; i++) {
      dist[i] = _infDist;
    }
    heap.len = 0;
    dist[src] = 0;
    heap.push(0, src);

    while (heap.len > 0) {
      heap.pop();
      final int curDist = heap.popDist;
      final int curNode = heap.popNode;
      if (curDist > dist[curNode]) continue;
      final int base = curNode * _deg;
      for (int k = 0; k < _deg; k++) {
        final int v = to[base + k];
        final int nd = curDist + wt[base + k];
        if (nd < dist[v]) {
          dist[v] = nd;
          heap.push(nd, v);
        }
      }
    }

    for (int i = 0; i < _numNodes; i++) {
      final int di = dist[i];
      checksum += di;
      if (di > maxDist) maxDist = di;
    }
  }

  print('RESULT=$checksum $maxDist');
}
