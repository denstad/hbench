const OP_CHAR = 0;
const OP_RANGE = 1;
const OP_ANY = 2;
const OP_SPLIT = 3;
const OP_JMP = 4;
const OP_MATCH = 5;

const NUM_STATES = 29;
const NUM_LINES = 400_000;
const LINE_LEN = 64;

const PROG_OP = new Uint8Array([
  OP_SPLIT, OP_ANY, OP_JMP,
  OP_SPLIT, OP_CHAR, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR, OP_CHAR, OP_CHAR,
  OP_RANGE, OP_SPLIT,
  OP_CHAR,
  OP_RANGE, OP_SPLIT,
  OP_SPLIT, OP_CHAR, OP_CHAR, OP_JMP, OP_CHAR, OP_CHAR,
  OP_SPLIT, OP_RANGE, OP_JMP, OP_RANGE, OP_SPLIT,
  OP_MATCH,
]);

const PROG_C1 = new Uint8Array([
  0, 0, 0,
  0, 101, 114, 114, 0, 119, 97, 114, 110,
  48, 0,
  58,
  97, 0,
  0, 100, 120, 0, 118, 107,
  0, 48, 0, 97, 0,
  0,
]);

const PROG_C2 = new Uint8Array([
  0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  57, 0,
  0,
  122, 0,
  0, 0, 0, 0, 0, 0,
  0, 57, 0, 102, 0,
  0,
]);

const PROG_X = new Uint16Array([
  3, 0, 0,
  4, 0, 0, 0, 12, 0, 0, 0, 0,
  0, 12,
  0,
  0, 15,
  18, 0, 0, 23, 0, 0,
  24, 0, 27, 0, 23,
  0,
]);

const PROG_Y = new Uint16Array([
  1, 0, 0,
  8, 0, 0, 0, 0, 0, 0, 0, 0,
  0, 14,
  0,
  0, 17,
  21, 0, 0, 0, 0, 0,
  26, 0, 0, 0, 28,
  0,
]);

const stack = new Uint16Array(64);
const cur = new Uint16Array(NUM_STATES);
const nxt = new Uint16Array(NUM_STATES);
const visited = new Uint32Array(NUM_STATES);
let gen = 0;

function addState(list: Uint16Array, len: number, g: number, pc: number): number {
  let sp = 0;
  stack[sp++] = pc;
  while (sp > 0) {
    const s = stack[--sp];
    if (visited[s] === g) {
      continue;
    }
    visited[s] = g;
    const op = PROG_OP[s];
    if (op === OP_SPLIT) {
      stack[sp++] = PROG_Y[s];
      stack[sp++] = PROG_X[s];
    } else if (op === OP_JMP) {
      stack[sp++] = PROG_X[s];
    } else {
      list[len++] = s;
    }
  }
  return len;
}

function nfaMatch(line: Uint8Array, len: number): boolean {
  gen = (gen + 1) >>> 0;
  let curLen = addState(cur, 0, gen, 0);

  for (let i = 0; i < len; i++) {
    const ch = line[i];
    let nxtLen = 0;
    gen = (gen + 1) >>> 0;
    for (let k = 0; k < curLen; k++) {
      const s = cur[k];
      const op = PROG_OP[s];
      if (op === OP_MATCH) {
        return true;
      } else if (op === OP_CHAR) {
        if (ch === PROG_C1[s]) {
          nxtLen = addState(nxt, nxtLen, gen, s + 1);
        }
      } else if (op === OP_RANGE) {
        if (ch >= PROG_C1[s] && ch <= PROG_C2[s]) {
          nxtLen = addState(nxt, nxtLen, gen, s + 1);
        }
      } else if (op === OP_ANY) {
        nxtLen = addState(nxt, nxtLen, gen, s + 1);
      }
    }
    curLen = nxtLen;
    for (let k = 0; k < curLen; k++) {
      cur[k] = nxt[k];
    }
    if (curLen === 0) {
      return false;
    }
  }

  for (let k = 0; k < curLen; k++) {
    if (PROG_OP[cur[k]] === OP_MATCH) {
      return true;
    }
  }
  return false;
}

let rngHi = 0xcafebabe;
let rngLo = 0x12345678;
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

const HEX = new TextEncoder().encode("0123456789abcdef");
const line = new Uint8Array(LINE_LEN);
let matches = 0;
let hHi = 0xcbf29ce4;
let hLo = 0x84222325;

const POW32_MOD_26 = 4294967296 % 26;
const POW32_MOD_10 = 4294967296 % 10;

for (let idx = 0; idx < NUM_LINES; idx++) {
  splitmix64Next();
  const r0Hi = smHi;
  const r0Lo = smLo;
  splitmix64Next();
  const r1Hi = smHi;
  const r1Lo = smLo;

  for (let i = 0; i < LINE_LEN; i++) {
    const addLo = r0Lo + i * 7 + idx;
    const sLo = addLo >>> 0;
    const sHi = (r0Hi + (addLo >= 0x100000000 ? 1 : 0)) >>> 0;
    line[i] = 97 + (((sHi % 26) * POW32_MOD_26 + sLo) % 26);
  }

  let pos = r0Lo & 31;
  const kind = (r0Lo >>> 8) & 7;
  if (kind < 5) {
    if ((kind & 1) === 0) {
      line[pos++] = 101;
      line[pos++] = 114;
      line[pos++] = 114;
    } else {
      line[pos++] = 119;
      line[pos++] = 97;
      line[pos++] = 114;
      line[pos++] = 110;
    }
    line[pos++] = 48 + (((r1Hi % 10) * POW32_MOD_10 + r1Lo) % 10);
    const shLo = ((r1Lo >>> 4) | (r1Hi << 28)) >>> 0;
    const shHi = r1Hi >>> 4;
    line[pos++] = 48 + (((shHi % 10) * POW32_MOD_10 + shLo) % 10);
    line[pos++] = kind === 4 ? 95 : 58;
    line[pos++] = 115;
    line[pos++] = 104;
    line[pos++] = 100;
    if ((r1Lo & 3) === 0) {
      line[pos++] = 100;
      line[pos++] = 120;
    } else if ((r1Lo & 3) === 1) {
      line[pos++] = 118;
      line[pos++] = 107;
    } else {
      line[pos++] = 103;
      line[pos++] = 108;
    }
    line[pos++] = HEX[(r1Lo >>> 8) & 15];
    line[pos++] = HEX[(r1Lo >>> 12) & 15];
  }

  if (nfaMatch(line, LINE_LEN)) {
    matches++;
    const lo = (hLo ^ idx) >>> 0;
    const pLo = lo * 0x1b3;
    hLo = pLo >>> 0;
    const carry = Math.floor(pLo / 4294967296);
    hHi = (Math.imul(hHi, 0x1b3) + carry + (lo << 8)) >>> 0;
  }
}

const checksum = (BigInt(hHi) << 32n) | BigInt(hLo);
console.log(`RESULT=${matches}:${checksum}`);
