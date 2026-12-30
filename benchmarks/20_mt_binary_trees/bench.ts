import { Worker, isMainThread, parentPort } from "node:worker_threads";

const MIN_DEPTH = 4;
const MAX_DEPTH = 16;
const ROUNDS = 2;
const THREADS = 16;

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

if (isMainThread) {
  const stretchDepth = MAX_DEPTH + 1;
  const stretch = makeTree(stretchDepth);
  const stretchCheck = checkTree(stretch);

  const longLived = makeTree(MAX_DEPTH);

  const url = new URL(import.meta.url);
  const sums = new Array<number>(THREADS).fill(0);
  const promises: Promise<void>[] = [];

  for (let t = 0; t < THREADS; t++) {
    promises.push(
      new Promise<void>((resolve, reject) => {
        const w = new Worker(url);
        w.on("message", (sum: number) => {
          sums[t] = sum;
        });
        w.on("error", reject);
        w.on("exit", (code) => {
          if (code !== 0) {
            reject(new Error(`worker exited with code ${code}`));
          } else {
            resolve();
          }
        });
      }),
    );
  }

  await Promise.all(promises);

  let totalCheck = 0;
  for (let t = 0; t < THREADS; t++) {
    totalCheck += sums[t];
  }
  const longCheck = checkTree(longLived);

  console.log(`RESULT=${stretchCheck}:${totalCheck}:${longCheck}`);
} else {
  let sum = 0;
  for (let r = 0; r < ROUNDS; r++) {
    for (let depth = MIN_DEPTH; depth <= MAX_DEPTH; depth += 2) {
      const iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) / THREADS;
      for (let i = 0; i < iters; i++) {
        const t = makeTree(depth);
        sum += checkTree(t);
      }
    }
  }
  parentPort!.postMessage(sum);
}
