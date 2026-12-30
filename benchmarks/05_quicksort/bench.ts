function insertionSort(hi: Uint32Array, lo: Uint32Array, left: number, right: number): void {
  for (let i = left + 1; i <= right; i++) {
    const kh = hi[i];
    const kl = lo[i];
    let j = i;
    while (j > left && (hi[j - 1] > kh || (hi[j - 1] === kh && lo[j - 1] > kl))) {
      hi[j] = hi[j - 1];
      lo[j] = lo[j - 1];
      j--;
    }
    hi[j] = kh;
    lo[j] = kl;
  }
}

function quicksort(hi: Uint32Array, lo: Uint32Array, n: number): void {
  if (n <= 1) {
    return;
  }
  const stackLo = new Int32Array(128);
  const stackHi = new Int32Array(128);
  let sp = 0;
  stackLo[sp] = 0;
  stackHi[sp] = n - 1;
  sp++;

  while (sp > 0) {
    sp--;
    let l = stackLo[sp];
    let r = stackHi[sp];

    while (r > l) {
      if (r - l <= 16) {
        insertionSort(hi, lo, l, r);
        break;
      }
      const mid = l + ((r - l) >>> 1);
      if (hi[mid] < hi[l] || (hi[mid] === hi[l] && lo[mid] < lo[l])) {
        let t = hi[l]; hi[l] = hi[mid]; hi[mid] = t;
        t = lo[l]; lo[l] = lo[mid]; lo[mid] = t;
      }
      if (hi[r] < hi[l] || (hi[r] === hi[l] && lo[r] < lo[l])) {
        let t = hi[l]; hi[l] = hi[r]; hi[r] = t;
        t = lo[l]; lo[l] = lo[r]; lo[r] = t;
      }
      if (hi[r] < hi[mid] || (hi[r] === hi[mid] && lo[r] < lo[mid])) {
        let t = hi[mid]; hi[mid] = hi[r]; hi[r] = t;
        t = lo[mid]; lo[mid] = lo[r]; lo[r] = t;
      }
      const ph = hi[mid];
      const pl = lo[mid];

      let i = l;
      let j = r;
      for (;;) {
        while (hi[i] < ph || (hi[i] === ph && lo[i] < pl)) {
          i++;
        }
        while (hi[j] > ph || (hi[j] === ph && lo[j] > pl)) {
          j--;
        }
        if (i >= j) {
          break;
        }
        let t = hi[i]; hi[i] = hi[j]; hi[j] = t;
        t = lo[i]; lo[i] = lo[j]; lo[j] = t;
        i++;
        j--;
      }

      if (j - l < r - (j + 1)) {
        if (j + 1 < r) {
          stackLo[sp] = j + 1;
          stackHi[sp] = r;
          sp++;
        }
        r = j;
      } else {
        if (l < j) {
          stackLo[sp] = l;
          stackHi[sp] = j;
          sp++;
        }
        l = j + 1;
      }
    }
  }
}

function main(): void {
  const n = 2_000_000;
  const hi = new Uint32Array(n);
  const lo = new Uint32Array(n);

  let sHi = 0x12345678;
  let sLo = 0x9abcdef0;
  for (let i = 0; i < n; i++) {
    const sumLo = sLo + 0x7f4a7c15;
    sLo = sumLo >>> 0;
    sHi = (sHi + 0x9e3779b9 + (sumLo >= 0x100000000 ? 1 : 0)) >>> 0;

    // z = (z ^ (z >> 30)) * 0xBF58476D_1CE4E5B9
    let zLo = (sLo ^ ((sLo >>> 30) | (sHi << 2))) >>> 0;
    let zHi = (sHi ^ (sHi >>> 30)) >>> 0;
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

    // z = (z ^ (z >> 27)) * 0x94D049BB_133111EB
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

    lo[i] = (zLo ^ ((zLo >>> 31) | (zHi << 1))) >>> 0;
    hi[i] = (zHi ^ (zHi >>> 31)) >>> 0;
  }

  quicksort(hi, lo, n);

  let ok = 1;
  for (let i = 1; i < n; i++) {
    if (hi[i - 1] > hi[i] || (hi[i - 1] === hi[i] && lo[i - 1] > lo[i])) {
      ok = 0;
      break;
    }
  }

  const v0 = (BigInt(hi[0]) << 32n) | BigInt(lo[0]);
  const vm = (BigInt(hi[n >>> 1]) << 32n) | BigInt(lo[n >>> 1]);
  const vn = (BigInt(hi[n - 1]) << 32n) | BigInt(lo[n - 1]);
  console.log(`RESULT=${ok}:${v0}:${vm}:${vn}`);
}

main();
