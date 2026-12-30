const FFT_N = 262_144;
const FFT_PASSES = 12;
const PI = 3.14159265358979323846;

function fftInplace(re: Float64Array, im: Float64Array, n: number): void {
  let j = 0;
  for (let i = 1; i < n; i++) {
    let bit = n >>> 1;
    while ((j & bit) !== 0) {
      j ^= bit;
      bit >>>= 1;
    }
    j ^= bit;
    if (i < j) {
      const tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      const ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }

  for (let len = 2; len <= n; len <<= 1) {
    const half = len >>> 1;
    const ang = (-2.0 * PI) / len;
    const wlenR = Math.cos(ang);
    const wlenI = Math.sin(ang);
    for (let i = 0; i < n; i += len) {
      let wr = 1.0;
      let wi = 0.0;
      for (let k = 0; k < half; k++) {
        const u = i + k;
        const v = u + half;
        const vr = re[v] * wr - im[v] * wi;
        const vi = re[v] * wi + im[v] * wr;
        const ur = re[u];
        const ui = im[u];
        re[u] = ur + vr;
        im[u] = ui + vi;
        re[v] = ur - vr;
        im[v] = ui - vi;
        const nwr = wr * wlenR - wi * wlenI;
        const nwi = wr * wlenI + wi * wlenR;
        wr = nwr;
        wi = nwi;
      }
    }
  }
}

const re = new Float64Array(FFT_N);
const im = new Float64Array(FFT_N);

let sumR = 0.0;
let sumI = 0.0;
for (let p = 0; p < FFT_PASSES; p++) {
  for (let i = 0; i < FFT_N; i++) {
    const v1 = (i * 73 + p * 31 + 19) & 1023;
    const v2 = (i * 19 + p * 97 + 7) & 1023;
    re[i] = (v1 - 512.0) / 512.0;
    im[i] = (v2 - 512.0) / 1024.0;
  }
  fftInplace(re, im, FFT_N);
  for (let i = 0; i < FFT_N; i += 17) {
    sumR += re[i];
    sumI += im[i];
  }
}

const qr = Math.trunc(sumR * 100.0 + (sumR < 0.0 ? -0.5 : 0.5));
const qi = Math.trunc(sumI * 100.0 + (sumI < 0.0 ? -0.5 : 0.5));
console.log(`RESULT=${qr}:${qi}`);
