interface HashMap {
  keysHi: Uint32Array;
  keysLo: Uint32Array;
  vals: Float64Array;
  states: Uint8Array;
  cap: number;
  count: number;
  used: number;
}

let mixResHi = 0;
let mixResLo = 0;

function mix64Pair(xHi: number, xLo: number): void {
  const sumLo = xLo + 0x7f4a7c15;
  let zLo = sumLo >>> 0;
  let zHi = (xHi + 0x9e3779b9 + (sumLo >= 0x100000000 ? 1 : 0)) >>> 0;

  zLo = (zLo ^ ((zLo >>> 30) | (zHi << 2))) >>> 0;
  zHi = (zHi ^ (zHi >>> 30)) >>> 0;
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

  mixResLo = (zLo ^ ((zLo >>> 31) | (zHi << 1))) >>> 0;
  mixResHi = (zHi ^ (zHi >>> 31)) >>> 0;
}

function hmAlloc(cap: number): HashMap {
  return {
    keysHi: new Uint32Array(cap),
    keysLo: new Uint32Array(cap),
    vals: new Float64Array(cap),
    states: new Uint8Array(cap),
    cap,
    count: 0,
    used: 0,
  };
}

function hmRehash(m: HashMap, newCap: number): void {
  const okHi = m.keysHi;
  const okLo = m.keysLo;
  const ov = m.vals;
  const os = m.states;
  const ocap = m.cap;
  m.keysHi = new Uint32Array(newCap);
  m.keysLo = new Uint32Array(newCap);
  m.vals = new Float64Array(newCap);
  m.states = new Uint8Array(newCap);
  m.cap = newCap;
  m.count = 0;
  m.used = 0;
  for (let i = 0; i < ocap; i++) {
    if (os[i] === 1) {
      hmPut(m, okHi[i], okLo[i], ov[i]);
    }
  }
}

function hmPut(m: HashMap, kHi: number, kLo: number, val: number): void {
  if ((m.used + 1) * 10 >= m.cap * 7) {
    const nextCap = m.count * 2 < m.cap ? m.cap : m.cap * 2;
    hmRehash(m, nextCap);
  }
  const mask = m.cap - 1;
  mix64Pair(kHi, kLo);
  let idx = mixResLo & mask;
  let firstTomb = -1;
  const states = m.states;
  const keysHi = m.keysHi;
  const keysLo = m.keysLo;
  const vals = m.vals;
  for (;;) {
    const st = states[idx];
    if (st === 0) {
      const target = firstTomb !== -1 ? firstTomb : idx;
      if (firstTomb === -1) {
        m.used++;
      }
      keysHi[target] = kHi;
      keysLo[target] = kLo;
      vals[target] = val;
      states[target] = 1;
      m.count++;
      return;
    }
    if (st === 1 && keysHi[idx] === kHi && keysLo[idx] === kLo) {
      vals[idx] = val;
      return;
    }
    if (st === 2 && firstTomb === -1) {
      firstTomb = idx;
    }
    idx = (idx + 1) & mask;
  }
}

function hmGet(m: HashMap, kHi: number, kLo: number): number {
  const mask = m.cap - 1;
  mix64Pair(kHi, kLo);
  let idx = mixResLo & mask;
  const states = m.states;
  const keysHi = m.keysHi;
  const keysLo = m.keysLo;
  const vals = m.vals;
  for (;;) {
    const st = states[idx];
    if (st === 0) {
      return -1;
    }
    if (st === 1 && keysHi[idx] === kHi && keysLo[idx] === kLo) {
      return vals[idx];
    }
    idx = (idx + 1) & mask;
  }
}

function hmDel(m: HashMap, kHi: number, kLo: number): void {
  const mask = m.cap - 1;
  mix64Pair(kHi, kLo);
  let idx = mixResLo & mask;
  const states = m.states;
  const keysHi = m.keysHi;
  const keysLo = m.keysLo;
  for (;;) {
    const st = states[idx];
    if (st === 0) {
      return;
    }
    if (st === 1 && keysHi[idx] === kHi && keysLo[idx] === kLo) {
      states[idx] = 2;
      m.count--;
      return;
    }
    idx = (idx + 1) & mask;
  }
}

const m = hmAlloc(16);

for (let i = 0; i < 1_500_000; i++) {
  mix64Pair(0, i + 1);
  hmPut(m, mixResHi, mixResLo, i * 3 + 7);
}
for (let i = 0; i < 500_000; i++) {
  mix64Pair(0, i + 1);
  hmDel(m, mixResHi, mixResLo);
}
for (let i = 1_500_000; i < 2_000_000; i++) {
  mix64Pair(0, i + 1);
  hmPut(m, mixResHi, mixResLo, i * 3 + 7);
}

let found = 0;
let vsum = 0;
for (let i = 0; i < 2_000_000; i++) {
  mix64Pair(0, i + 1);
  const v = hmGet(m, mixResHi, mixResLo);
  if (v !== -1) {
    found++;
    vsum += v;
  }
}

console.log(`RESULT=${m.count}:${found}:${vsum}`);
