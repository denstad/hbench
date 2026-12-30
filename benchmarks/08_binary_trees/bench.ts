interface TreeNode {
  left: TreeNode | null;
  right: TreeNode | null;
}

function makeTree(depth: number): TreeNode {
  if (depth > 0) {
    return {
      left: makeTree(depth - 1),
      right: makeTree(depth - 1),
    };
  }
  return { left: null, right: null };
}

function checkTree(n: TreeNode): number {
  if (n.left === null) {
    return 1;
  }
  return 1 + checkTree(n.left) + checkTree(n.right!);
}

const MIN_DEPTH = 4;
const MAX_DEPTH = 16;
const STRETCH_DEPTH = MAX_DEPTH + 1;

const stretch = makeTree(STRETCH_DEPTH);
const stretchCheck = checkTree(stretch);

const longLived = makeTree(MAX_DEPTH);

let totalCheck = 0;
for (let depth = MIN_DEPTH; depth <= MAX_DEPTH; depth += 2) {
  const iterations = 1 << (MAX_DEPTH - depth + MIN_DEPTH);
  let check = 0;
  for (let i = 0; i < iterations; i++) {
    const t = makeTree(depth);
    check += checkTree(t);
  }
  totalCheck += check;
}

const longCheck = checkTree(longLived);

console.log(`RESULT=${stretchCheck}:${totalCheck}:${longCheck}`);
