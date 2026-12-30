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

void main() {
  const int minDepth = 4;
  const int maxDepth = 16;
  const int stretchDepth = maxDepth + 1;

  final int stretchCheck = checkTree(makeTree(stretchDepth));
  final Node longLived = makeTree(maxDepth);

  int totalCheck = 0;
  for (int depth = minDepth; depth <= maxDepth; depth += 2) {
    final int iterations = 1 << (maxDepth - depth + minDepth);
    int check = 0;
    for (int i = 0; i < iterations; i++) {
      check += checkTree(makeTree(depth));
    }
    totalCheck += check;
  }

  final int longCheck = checkTree(longLived);
  print('RESULT=$stretchCheck:$totalCheck:$longCheck');
}
