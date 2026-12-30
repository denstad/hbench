const CORPUS_LEN = 16 * 1024 * 1024;
const HASH_SIZE = 65536;
const MAX_DIST = 32767;
const MAX_MATCH = 131;

function loadU32Le(p: Uint8Array, off: number): number {
  return (p[off] | (p[off + 1] << 8) | (p[off + 2] << 16) | (p[off + 3] << 24)) >>> 0;
}

function hash4(v: number): number {
  return Math.imul(v, 2654435761) >>> 16;
}

function lz77Compress(src: Uint8Array, n: number, dst: Uint8Array): number {
  const ht = new Uint32Array(HASH_SIZE);
  ht.fill(0xffffffff);

  let ip = 0;
  let op = 0;
  let litStart = 0;

  while (ip + 4 <= n) {
    const h = hash4(loadU32Le(src, ip));
    const cand = ht[h];
    ht[h] = ip;

    let bestLen = 0;
    let bestDist = 0;
    if (cand !== 0xffffffff && ip > cand && ip - cand <= MAX_DIST) {
      const dist = ip - cand;
      let maxL = n - ip;
      if (maxL > MAX_MATCH) {
        maxL = MAX_MATCH;
      }
      let mlen = 0;
      while (mlen < maxL && src[cand + mlen] === src[ip + mlen]) {
        mlen++;
      }
      if (mlen >= 4) {
        bestLen = mlen;
        bestDist = dist;
      }
    }

    if (bestLen >= 4) {
      while (litStart < ip) {
        let chunk = ip - litStart;
        if (chunk > 128) {
          chunk = 128;
        }
        dst[op++] = chunk - 1;
        for (let k = 0; k < chunk; k++) {
          dst[op + k] = src[litStart + k];
        }
        op += chunk;
        litStart += chunk;
      }
      dst[op++] = 128 + (bestLen - 4);
      dst[op++] = bestDist & 0xff;
      dst[op++] = (bestDist >>> 8) & 0xff;

      const nextIp = ip + bestLen;
      let cur = ip + 1;
      while (cur < nextIp && cur + 4 <= n) {
        ht[hash4(loadU32Le(src, cur))] = cur;
        cur++;
      }
      ip = nextIp;
      litStart = ip;
    } else {
      ip++;
    }
  }

  while (litStart < n) {
    let chunk = n - litStart;
    if (chunk > 128) {
      chunk = 128;
    }
    dst[op++] = chunk - 1;
    for (let k = 0; k < chunk; k++) {
      dst[op + k] = src[litStart + k];
    }
    op += chunk;
    litStart += chunk;
  }

  return op;
}

function lz77Decompress(src: Uint8Array, compLen: number, dst: Uint8Array): number {
  let ip = 0;
  let op = 0;
  while (ip < compLen) {
    const tag = src[ip++];
    if (tag < 128) {
      const len = tag + 1;
      for (let k = 0; k < len; k++) {
        dst[op + k] = src[ip + k];
      }
      ip += len;
      op += len;
    } else {
      const len = tag - 128 + 4;
      const dist = src[ip] | (src[ip + 1] << 8);
      ip += 2;
      const matchPos = op - dist;
      for (let k = 0; k < len; k++) {
        dst[op + k] = dst[matchPos + k];
      }
      op += len;
    }
  }
  return op;
}

const src = new Uint8Array(CORPUS_LEN);
const comp = new Uint8Array(CORPUS_LEN + (CORPUS_LEN >>> 5) + 64);
const dec = new Uint8Array(CORPUS_LEN);

const phrase = new TextEncoder().encode(
  "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n",
);
const plen = phrase.length;

let rngHi = 0x12345678;
let rngLo = 0x9abcdef0;
let pos = 0;

while (pos < CORPUS_LEN) {
  const sumLo = rngLo + 0x7f4a7c15;
  rngLo = sumLo >>> 0;
  rngHi = (rngHi + 0x9e3779b9 + (sumLo >= 0x100000000 ? 1 : 0)) >>> 0;

  let zLo = (rngLo ^ ((rngLo >>> 30) | (rngHi << 2))) >>> 0;
  let zHi = (rngHi ^ (rngHi >>> 30)) >>> 0;
  {
    const a0 = zLo & 0xffff;
    const a1 = zLo >>> 16;
    const p00 = a0 * 0xe5b9;
    const p01 = a0 * 0x1ce4;
    const p10 = a1 * 0xe5b9;
    const p11 = a1 * 0x1ce4;
    const mid = (p00 >>> 16) + (p01 & 0xffff) + (p10 & 0xffff);
    const nLo = ((p00 & 0xffff) | (mid << 16)) >>> 0;
    const carry = (mid >>> 16) + (p01 >>> 16) + (p10 >>> 16) + p11;
    zHi = (Math.imul(zHi, 0x1ce4e5b9) + Math.imul(zLo, 0xbf58476d) + carry) >>> 0;
    zLo = nLo;
  }

  zLo = (zLo ^ ((zLo >>> 27) | (zHi << 5))) >>> 0;
  zHi = (zHi ^ (zHi >>> 27)) >>> 0;
  {
    const a0 = zLo & 0xffff;
    const a1 = zLo >>> 16;
    const p00 = a0 * 0x11eb;
    const p01 = a0 * 0x1331;
    const p10 = a1 * 0x11eb;
    const p11 = a1 * 0x1331;
    const mid = (p00 >>> 16) + (p01 & 0xffff) + (p10 & 0xffff);
    const nLo = ((p00 & 0xffff) | (mid << 16)) >>> 0;
    const carry = (mid >>> 16) + (p01 >>> 16) + (p10 >>> 16) + p11;
    zHi = (Math.imul(zHi, 0x133111eb) + Math.imul(zLo, 0x94d049bb) + carry) >>> 0;
    zLo = nLo;
  }

  const outLo = (zLo ^ ((zLo >>> 31) | (zHi << 1))) >>> 0;
  const outHi = (zHi ^ (zHi >>> 31)) >>> 0;

  if ((outLo & 3) !== 0) {
    let take = CORPUS_LEN - pos;
    if (take > plen) {
      take = plen;
    }
    for (let k = 0; k < take; k++) {
      src[pos + k] = phrase[k];
    }
    if (take > 12) {
      src[pos + 11] = 48 + ((outLo >>> 4) & 7);
    }
    pos += take;
  } else {
    let run = 8 + ((outLo >>> 8) & 15);
    if (run > CORPUS_LEN - pos) {
      run = CORPUS_LEN - pos;
    }
    for (let k = 0; k < run; k++) {
      const byteVal = (k & 7) < 4 ? outLo >>> ((k & 3) * 8) : outHi >>> ((k & 3) * 8);
      src[pos + k] = (byteVal ^ (pos + k)) & 0xff;
    }
    pos += run;
  }
}

const compLen = lz77Compress(src, CORPUS_LEN, comp);
const decLen = lz77Decompress(comp, compLen, dec);
if (decLen !== CORPUS_LEN) {
  throw new Error("decompress length mismatch");
}
for (let i = 0; i < CORPUS_LEN; i++) {
  if (src[i] !== dec[i]) {
    throw new Error("decompress content mismatch");
  }
}

let hHi = 0xcbf29ce4;
let hLo = 0x84222325;
for (let i = 0; i < CORPUS_LEN; i++) {
  const lo = (hLo ^ dec[i]) >>> 0;
  const pLo = lo * 0x1b3;
  hLo = pLo >>> 0;
  const carry = Math.floor(pLo / 4294967296);
  hHi = (Math.imul(hHi, 0x1b3) + carry + (lo << 8)) >>> 0;
}

const hash = (BigInt(hHi) << 32n) | BigInt(hLo);
console.log(`RESULT=${compLen}:${hash}`);
