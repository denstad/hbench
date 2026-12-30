import 'dart:isolate';

const int _minDepth = 4;
const int _maxDepth = 16;
const int _rounds = 2;
const int _threads = 16;

class Node {
  final Node? left;
  final Node? right;

  Node(this.left, this.right);
}

Node makeTree(int depth) {
  if (depth > 0) {
    return Node(makeTree(depth - 1), makeTree(depth - 1));
  }
  return Node(null, null);
}

int checkTree(Node n) {
  final Node? l = n.left;
  if (l == null) return 1;
  return 1 + checkTree(l) + checkTree(n.right!);
}

int _worker() {
  int sum = 0;
  for (int r = 0; r < _rounds; r++) {
    for (int depth = _minDepth; depth <= _maxDepth; depth += 2) {
      final int iters = (1 << (_maxDepth - depth + _minDepth)) ~/ _threads;
      for (int i = 0; i < iters; i++) {
        sum += checkTree(makeTree(depth));
      }
    }
  }
  return sum;
}

Future<void> main() async {
  const int stretchDepth = _maxDepth + 1;
  final int stretchCheck = checkTree(makeTree(stretchDepth));
  final Node longLived = makeTree(_maxDepth);

  final List<int> results = await Future.wait<int>(
    List<Future<int>>.generate(
      _threads,
      (_) => Isolate.run(_worker),
    ),
  );

  int totalCheck = 0;
  for (int t = 0; t < _threads; t++) {
    totalCheck += results[t];
  }

  final int longCheck = checkTree(longLived);
  print('RESULT=$stretchCheck:$totalCheck:$longCheck');
}
