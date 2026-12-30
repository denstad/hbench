function runSieve(limit: number): [number, number] {
  const maxK = (limit - 1) >>> 1;
  const nbytes = (maxK >>> 3) + 1;
  const bits = new Uint8Array(nbytes);

  for (let k = 1; ; k++) {
    const p = (k << 1) + 1;
    if (p * p > limit) {
      break;
    }
    if (((bits[k >>> 3] >>> (k & 7)) & 1) === 0) {
      let j = (p * p - 1) >>> 1;
      while (j <= maxK) {
        bits[j >>> 3] |= 1 << (j & 7);
        j += p;
      }
    }
  }

  let count = 1;
  let xsum = 2;
  for (let k = 1; k <= maxK; k++) {
    if (((bits[k >>> 3] >>> (k & 7)) & 1) === 0) {
      count++;
      xsum = (xsum ^ ((k << 1) + 1)) >>> 0;
    }
  }

  return [count, xsum];
}

const [count, xsum] = runSieve(100_000_000);
console.log(`RESULT=${count}:${xsum}`);
