import { Worker, isMainThread, parentPort, workerData } from "node:worker_threads";

const WIDTH = 4096;
const HEIGHT = 4096;
const MAX_ITER = 256;
const THREADS = 16;

interface WorkerInput {
  tid: number;
  imgSab: SharedArrayBuffer;
}

interface WorkerOutput {
  tid: number;
  inside: number;
  iters: number;
  hashHi: number;
  hashLo: number;
}

function runWorker(tid: number, img: Uint8Array): WorkerOutput {
  const rowBytes = WIDTH >>> 3;
  const invW = 2.0 / WIDTH;
  const invH = 2.0 / HEIGHT;
  let inside = 0;
  let totalIters = 0;
  let xorHi = 0;
  let xorLo = 0;

  for (let y = tid; y < HEIGHT; y += THREADS) {
    const ci = y * invH - 1.0;
    const rowOff = y * rowBytes;
    let byteAcc = 0;

    const k = y + 1;
    const pLo = k * 0x7f4a7c15;
    const mLo = pLo >>> 0;
    const mHi = (Math.imul(k, 0x9e3779b9) + Math.floor(pLo / 4294967296)) >>> 0;
    let rhHi = (0xcbf29ce4 ^ mHi) >>> 0;
    let rhLo = (0x84222325 ^ mLo) >>> 0;

    for (let x = 0; x < WIDTH; x++) {
      const cr = x * invW - 1.5;
      let zr = 0.0;
      let zi = 0.0;
      let iter = 0;
      while (iter < MAX_ITER) {
        const zr2 = zr * zr;
        const zi2 = zi * zi;
        if (zr2 + zi2 > 4.0) {
          break;
        }
        zi = 2.0 * zr * zi + ci;
        zr = zr2 - zi2 + cr;
        iter++;
      }
      totalIters += iter;
      byteAcc = (byteAcc << 1) & 0xff;
      if (iter === MAX_ITER) {
        byteAcc |= 1;
        inside++;
      }
      if ((x & 7) === 7) {
        img[rowOff + (x >>> 3)] = byteAcc;
        const lo = (rhLo ^ byteAcc) >>> 0;
        const fLo = lo * 0x1b3;
        rhLo = fLo >>> 0;
        const carry = Math.floor(fLo / 4294967296);
        rhHi = (Math.imul(rhHi, 0x1b3) + carry + (lo << 8)) >>> 0;
        byteAcc = 0;
      }
    }
    xorHi = (xorHi ^ rhHi) >>> 0;
    xorLo = (xorLo ^ rhLo) >>> 0;
  }

  return { tid, inside, iters: totalIters, hashHi: xorHi, hashLo: xorLo };
}

if (isMainThread) {
  const imgSab = new SharedArrayBuffer((WIDTH >>> 3) * HEIGHT);
  const url = new URL(import.meta.url);
  const results = new Array<WorkerOutput>(THREADS);

  const promises: Promise<void>[] = [];
  for (let t = 0; t < THREADS; t++) {
    promises.push(
      new Promise<void>((resolve, reject) => {
        const w = new Worker(url, { workerData: { tid: t, imgSab } as WorkerInput });
        w.on("message", (msg: WorkerOutput) => {
          results[msg.tid] = msg;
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

  let inside = 0;
  let iters = 0;
  let hashHi = 0;
  let hashLo = 0;
  for (let t = 0; t < THREADS; t++) {
    inside += results[t].inside;
    iters += results[t].iters;
    hashHi = (hashHi ^ results[t].hashHi) >>> 0;
    hashLo = (hashLo ^ results[t].hashLo) >>> 0;
  }

  const hash = (BigInt(hashHi) << 32n) | BigInt(hashLo);
  console.log(`RESULT=${inside}:${iters}:${hash}`);
} else {
  const data = workerData as WorkerInput;
  const img = new Uint8Array(data.imgSab);
  parentPort!.postMessage(runWorker(data.tid, img));
}
