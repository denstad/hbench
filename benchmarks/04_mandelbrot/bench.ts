function runMandelbrot(w: number, h: number, maxIter: number): [number, bigint] {
  const rowBytes = w >>> 3;
  const img = new Uint8Array(rowBytes * h);

  let inside = 0;
  const invW = 2.0 / w;
  const invH = 2.0 / h;

  for (let y = 0; y < h; y++) {
    const ci = y * invH - 1.0;
    const rowOff = y * rowBytes;
    let byteAcc = 0;
    for (let x = 0; x < w; x++) {
      const cr = x * invW - 1.5;
      let zr = 0.0;
      let zi = 0.0;
      let iter = 0;
      while (iter < maxIter) {
        const zr2 = zr * zr;
        const zi2 = zi * zi;
        if (zr2 + zi2 > 4.0) {
          break;
        }
        zi = 2.0 * zr * zi + ci;
        zr = zr2 - zi2 + cr;
        iter++;
      }
      byteAcc = (byteAcc << 1) & 0xff;
      if (iter === maxIter) {
        byteAcc |= 1;
        inside++;
      }
      if ((x & 7) === 7) {
        img[rowOff + (x >>> 3)] = byteAcc;
        byteAcc = 0;
      }
    }
  }

  // FNV-1a 64-bit: 14695981039346656037 = 0xcbf29ce4_84222325, prime = 0x100_000001b3
  let hHi = 0xcbf29ce4;
  let hLo = 0x84222325;
  const total = rowBytes * h;
  for (let i = 0; i < total; i++) {
    const lo = (hLo ^ img[i]) >>> 0;
    const pLo = lo * 0x1b3;
    hLo = pLo >>> 0;
    const carry = Math.floor(pLo / 4294967296);
    hHi = (Math.imul(hHi, 0x1b3) + carry + (lo << 8)) >>> 0;
  }

  const hash = (BigInt(hHi) << 32n) | BigInt(hLo);
  return [inside, hash];
}

const [inside, hash] = runMandelbrot(2048, 2048, 256);
console.log(`RESULT=${inside}:${hash}`);
