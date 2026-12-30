const NUM_NODES = 200_000;
const DEG = 6;
const NUM_EDGES = NUM_NODES * DEG;
const INF_DIST = 1e15;

let rngHi = 0x12345678;
let rngLo = 0x9abcdef0;
let smHi = 0;
let smLo = 0;

function splitmix64Next(): void {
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

  smLo = (zLo ^ ((zLo >>> 31) | (zHi << 1))) >>> 0;
  smHi = (zHi ^ (zHi >>> 31)) >>> 0;
}

const to = new Uint32Array(NUM_EDGES);
const wt = new Uint32Array(NUM_EDGES);
const dist = new Float64Array(NUM_NODES);

const POW32_MOD_NODES = 4294967296 % NUM_NODES;
const POW32_MOD_997 = 4294967296 % 997;

for (let u = 0; u < NUM_NODES; u++) {
  const base = u * DEG;
  to[base] = u + 1 < NUM_NODES ? u + 1 : 0;
  splitmix64Next();
  wt[base] = (((smHi % 997) * POW32_MOD_997 + smLo) % 997) + 1;
  for (let k = 1; k < DEG; k++) {
    splitmix64Next();
    to[base + k] = ((smHi % NUM_NODES) * POW32_MOD_NODES + smLo) % NUM_NODES;
    splitmix64Next();
    wt[base + k] = (((smHi % 997) * POW32_MOD_997 + smLo) % 997) + 1;
  }
}

let hCap = 1024;
let hDist = new Float64Array(hCap);
let hNode = new Uint32Array(hCap);
let hLen = 0;

function heapPush(d: number, node: number): void {
  if (hLen === hCap) {
    hCap *= 2;
    const nd = new Float64Array(hCap);
    const nn = new Uint32Array(hCap);
    nd.set(hDist);
    nn.set(hNode);
    hDist = nd;
    hNode = nn;
  }
  let i = hLen++;
  while (i > 0) {
    const p = (i - 1) >>> 1;
    if (hDist[p] <= d) {
      break;
    }
    hDist[i] = hDist[p];
    hNode[i] = hNode[p];
    i = p;
  }
  hDist[i] = d;
  hNode[i] = node;
}

let popDist = 0;
let popNode = 0;

function heapPop(): void {
  popDist = hDist[0];
  popNode = hNode[0];
  const n = --hLen;
  if (n > 0) {
    const lastD = hDist[n];
    const lastN = hNode[n];
    let i = 0;
    for (;;) {
      const l = (i << 1) + 1;
      if (l >= n) {
        break;
      }
      const r = l + 1;
      const c = r < n && hDist[r] < hDist[l] ? r : l;
      if (lastD <= hDist[c]) {
        break;
      }
      hDist[i] = hDist[c];
      hNode[i] = hNode[c];
      i = c;
    }
    hDist[i] = lastD;
    hNode[i] = lastN;
  }
}

let checksum = 0;
let maxDist = 0;

for (let src = 0; src < 3; src++) {
  dist.fill(INF_DIST);
  hLen = 0;
  dist[src] = 0;
  heapPush(0, src);

  while (hLen > 0) {
    heapPop();
    const cd = popDist;
    const cn = popNode;
    if (cd > dist[cn]) {
      continue;
    }
    const base = cn * DEG;
    for (let k = 0; k < DEG; k++) {
      const v = to[base + k];
      const nd = cd + wt[base + k];
      if (nd < dist[v]) {
        dist[v] = nd;
        heapPush(nd, v);
      }
    }
  }

  for (let i = 0; i < NUM_NODES; i++) {
    const d = dist[i];
    checksum += d;
    if (d > maxDist) {
      maxDist = d;
    }
  }
}

console.log(`RESULT=${checksum} ${maxDist}`);
