import { Worker, isMainThread, workerData } from "node:worker_threads";

const MAT_N = 1024;
const THREADS = 16;

interface WorkerInput {
  r0: number;
  r1: number;
  aSab: SharedArrayBuffer;
  bSab: SharedArrayBuffer;
  cSab: SharedArrayBuffer;
}

if (isMainThread) {
  const n = MAT_N;
  const nn = n * n;
  const byteLen = nn * Float64Array.BYTES_PER_ELEMENT;
  const aSab = new SharedArrayBuffer(byteLen);
  const bSab = new SharedArrayBuffer(byteLen);
  const cSab = new SharedArrayBuffer(byteLen);

  const a = new Float64Array(aSab);
  const b = new Float64Array(bSab);
  const c = new Float64Array(cSab);

  for (let i = 0; i < n; i++) {
    const row = i * n;
    for (let j = 0; j < n; j++) {
      a[row + j] = (((i * 131 + j * 17) & 1023) - 512.0) / 512.0;
      b[row + j] = (((i * 37 + j * 97) & 1023) - 512.0) / 512.0;
    }
  }

  const url = new URL(import.meta.url);
  const rowsPer = n / THREADS;
  const promises: Promise<void>[] = [];
  for (let t = 0; t < THREADS; t++) {
    const r0 = t * rowsPer;
    const r1 = r0 + rowsPer;
    promises.push(
      new Promise<void>((resolve, reject) => {
        const w = new Worker(url, {
          workerData: { r0, r1, aSab, bSab, cSab } as WorkerInput,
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

  let trace = 0.0;
  for (let i = 0; i < n; i++) {
    trace += c[i * n + i];
  }
  let sample = 0.0;
  for (let idx = 0; idx < nn; idx += 7) {
    sample += c[idx];
  }

  const tr = Math.trunc(trace * 1_000_000.0 + (trace < 0.0 ? -0.5 : 0.5));
  const sp = Math.trunc(sample * 1_000_000.0 + (sample < 0.0 ? -0.5 : 0.5));
  console.log(`RESULT=${tr}:${sp}`);
} else {
  const { r0, r1, aSab, bSab, cSab } = workerData as WorkerInput;
  const n = MAT_N;
  const a = new Float64Array(aSab);
  const b = new Float64Array(bSab);
  const c = new Float64Array(cSab);

  for (let i = r0; i < r1; i++) {
    const ciOff = i * n;
    for (let j = 0; j < n; j++) {
      c[ciOff + j] = 0.0;
    }
    for (let k = 0; k < n; k++) {
      const aik = a[ciOff + k];
      const bkOff = k * n;
      for (let j = 0; j < n; j++) {
        c[ciOff + j] += aik * b[bkOff + j];
      }
    }
  }
}
