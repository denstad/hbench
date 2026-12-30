function runMatmul(n: number): [number, number] {
  const nn = n * n;
  const a = new Float64Array(nn);
  const b = new Float64Array(nn);
  const c = new Float64Array(nn);

  for (let i = 0; i < n; i++) {
    const row = i * n;
    for (let j = 0; j < n; j++) {
      a[row + j] = (((i * 131 + j * 17) & 1023) - 512.0) / 512.0;
      b[row + j] = (((i * 37 + j * 97) & 1023) - 512.0) / 512.0;
    }
  }

  for (let i = 0; i < n; i++) {
    const ciOff = i * n;
    for (let k = 0; k < n; k++) {
      const aik = a[ciOff + k];
      const bkOff = k * n;
      for (let j = 0; j < n; j++) {
        c[ciOff + j] += aik * b[bkOff + j];
      }
    }
  }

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
  return [tr, sp];
}

const [tr, sp] = runMatmul(512);
console.log(`RESULT=${tr}:${sp}`);
