import { Worker, isMainThread, workerData } from "node:worker_threads";

const IV = new Uint32Array([
  0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
  0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
]);

const MSG_PERM = new Uint8Array([2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]);

const FLAG_CHUNK_START = 1;
const FLAG_CHUNK_END = 2;
const FLAG_PARENT = 4;
const FLAG_ROOT = 8;

const THREADS = 16;
const CHUNK_BYTES = 4 * 1024 * 1024;
const NUM_TASKS = 64;

interface WorkerInput {
  tid: number;
  bufSab: SharedArrayBuffer;
  digestsSab: SharedArrayBuffer;
}

const st = new Uint32Array(16);
const mBuf = new Uint32Array(16);
const mTmp = new Uint32Array(16);
const chunkCv = new Uint32Array(8);
const chunkWords = new Uint32Array(16);
const compOut = new Uint32Array(16);
const parentWords = new Uint32Array(16);
const newCv = new Uint32Array(8);

function gFn(a: number, b: number, c: number, d: number, mx: number, my: number): void {
  let sa = (st[a] + st[b] + mx) | 0;
  let sd = st[d] ^ sa;
  sd = (sd >>> 16) | (sd << 16);
  let sc = (st[c] + sd) | 0;
  let sb = st[b] ^ sc;
  sb = (sb >>> 12) | (sb << 20);
  sa = (sa + sb + my) | 0;
  sd = sd ^ sa;
  sd = (sd >>> 8) | (sd << 24);
  sc = (sc + sd) | 0;
  sb = sb ^ sc;
  sb = (sb >>> 7) | (sb << 25);
  st[a] = sa >>> 0;
  st[b] = sb >>> 0;
  st[c] = sc >>> 0;
  st[d] = sd >>> 0;
}

function blake3Compress(
  cv: Uint32Array,
  blockWords: Uint32Array,
  counterLo: number,
  counterHi: number,
  blockLen: number,
  flags: number,
  out: Uint32Array,
): void {
  for (let i = 0; i < 8; i++) {
    st[i] = cv[i];
  }
  st[8] = IV[0];
  st[9] = IV[1];
  st[10] = IV[2];
  st[11] = IV[3];
  st[12] = counterLo >>> 0;
  st[13] = counterHi >>> 0;
  st[14] = blockLen >>> 0;
  st[15] = flags >>> 0;

  for (let i = 0; i < 16; i++) {
    mBuf[i] = blockWords[i];
  }

  for (let r = 0; r < 7; r++) {
    gFn(0, 4, 8, 12, mBuf[0], mBuf[1]);
    gFn(1, 5, 9, 13, mBuf[2], mBuf[3]);
    gFn(2, 6, 10, 14, mBuf[4], mBuf[5]);
    gFn(3, 7, 11, 15, mBuf[6], mBuf[7]);
    gFn(0, 5, 10, 15, mBuf[8], mBuf[9]);
    gFn(1, 6, 11, 12, mBuf[10], mBuf[11]);
    gFn(2, 7, 8, 13, mBuf[12], mBuf[13]);
    gFn(3, 4, 9, 14, mBuf[14], mBuf[15]);
    if (r < 6) {
      for (let i = 0; i < 16; i++) {
        mTmp[i] = mBuf[MSG_PERM[i]];
      }
      for (let i = 0; i < 16; i++) {
        mBuf[i] = mTmp[i];
      }
    }
  }

  for (let i = 0; i < 8; i++) {
    out[i] = (st[i] ^ st[i + 8]) >>> 0;
    out[i + 8] = (st[i + 8] ^ cv[i]) >>> 0;
  }
}

function hashChunk1024(buf: Uint8Array, off: number, chunkCounter: number, outCv: Uint32Array): void {
  for (let i = 0; i < 8; i++) {
    chunkCv[i] = IV[i];
  }
  const cLo = chunkCounter >>> 0;
  const cHi = Math.floor(chunkCounter / 4294967296) >>> 0;
  for (let b = 0; b < 16; b++) {
    const bp = off + b * 64;
    for (let i = 0; i < 16; i++) {
      const p = bp + (i << 2);
      chunkWords[i] = (buf[p] | (buf[p + 1] << 8) | (buf[p + 2] << 16) | (buf[p + 3] << 24)) >>> 0;
    }
    let fl = 0;
    if (b === 0) {
      fl |= FLAG_CHUNK_START;
    }
    if (b === 15) {
      fl |= FLAG_CHUNK_END;
    }
    blake3Compress(chunkCv, chunkWords, cLo, cHi, 64, fl, compOut);
    for (let i = 0; i < 8; i++) {
      chunkCv[i] = compOut[i];
    }
  }
  for (let i = 0; i < 8; i++) {
    outCv[i] = chunkCv[i];
  }
}

if (isMainThread) {
  const bufSab = new SharedArrayBuffer(CHUNK_BYTES);
  const digestsSab = new SharedArrayBuffer(NUM_TASKS * 32);
  const buf = new Uint8Array(bufSab);
  for (let i = 0; i < CHUNK_BYTES; i++) {
    buf[i] = ((i * 31 + 17) ^ (i >>> 7)) & 0xff;
  }

  const url = new URL(import.meta.url);
  const promises: Promise<void>[] = [];
  for (let t = 0; t < THREADS; t++) {
    promises.push(
      new Promise<void>((resolve, reject) => {
        const w = new Worker(url, {
          workerData: { tid: t, bufSab, digestsSab } as WorkerInput,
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

  const digests = new Uint8Array(digestsSab);
  const xorD = new Uint8Array(32);
  let fnvHi = 0xcbf29ce4;
  let fnvLo = 0x84222325;
  for (let t = 0; t < NUM_TASKS; t++) {
    const base = t * 32;
    for (let k = 0; k < 32; k++) {
      const b = digests[base + k];
      xorD[k] ^= b;
      const lo = (fnvLo ^ b) >>> 0;
      const pLo = lo * 0x1b3;
      fnvLo = pLo >>> 0;
      const carry = Math.floor(pLo / 4294967296);
      fnvHi = (Math.imul(fnvHi, 0x1b3) + carry + (lo << 8)) >>> 0;
    }
  }

  let hex = "";
  for (let k = 0; k < 32; k++) {
    hex += xorD[k].toString(16).padStart(2, "0");
  }
  const fnv = (BigInt(fnvHi) << 32n) | BigInt(fnvLo);
  console.log(`RESULT=${hex}:${fnv}`);
} else {
  const { tid, bufSab, digestsSab } = workerData as WorkerInput;
  const buf = new Uint8Array(bufSab);
  const digests = new Uint8Array(digestsSab);
  const cvStack = new Uint32Array(32 * 8);

  for (let taskId = tid; taskId < NUM_TASKS; taskId += THREADS) {
    let stackLen = 0;
    let localChunks = 0;
    const baseCounter = taskId * 4096;

    for (let off = 0; off < CHUNK_BYTES; off += 1024) {
      hashChunk1024(buf, off, baseCounter + localChunks, newCv);
      localChunks++;
      let totalChunks = localChunks;
      while ((totalChunks & 1) === 0) {
        stackLen--;
        const base = stackLen * 8;
        for (let i = 0; i < 8; i++) {
          parentWords[i] = cvStack[base + i];
        }
        for (let i = 0; i < 8; i++) {
          parentWords[8 + i] = newCv[i];
        }
        let fl = FLAG_PARENT;
        if (totalChunks === 4096 && stackLen === 0) {
          fl |= FLAG_ROOT;
        }
        blake3Compress(IV, parentWords, 0, 0, 64, fl, compOut);
        for (let i = 0; i < 8; i++) {
          newCv[i] = compOut[i];
        }
        totalChunks >>>= 1;
      }
      const base = stackLen * 8;
      for (let i = 0; i < 8; i++) {
        cvStack[base + i] = newCv[i];
      }
      stackLen++;
    }

    const dst = taskId * 32;
    for (let i = 0; i < 8; i++) {
      const word = cvStack[i];
      digests[dst + i * 4] = word & 0xff;
      digests[dst + i * 4 + 1] = (word >>> 8) & 0xff;
      digests[dst + i * 4 + 2] = (word >>> 16) & 0xff;
      digests[dst + i * 4 + 3] = (word >>> 24) & 0xff;
    }
  }
}
