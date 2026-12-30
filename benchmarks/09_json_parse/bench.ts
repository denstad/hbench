interface Parser {
  buf: Uint8Array;
  len: number;
  pos: number;
  objCount: number;
  strBytes: number;
  intSum: number;
  decSum: number;
  trueCount: number;
}

function skipWs(p: Parser): void {
  const buf = p.buf;
  const len = p.len;
  let pos = p.pos;
  while (pos < len) {
    const c = buf[pos];
    if (c === 32 || c === 10 || c === 13 || c === 9) {
      pos++;
    } else {
      break;
    }
  }
  p.pos = pos;
}

function parseString(p: Parser): void {
  const buf = p.buf;
  const len = p.len;
  let pos = p.pos + 1;
  let bytes = p.strBytes;
  while (pos < len) {
    const c = buf[pos++];
    if (c === 34) {
      p.pos = pos;
      p.strBytes = bytes;
      return;
    }
    if (c === 92 && pos < len) {
      pos++;
      bytes++;
    } else {
      bytes++;
    }
  }
  p.pos = pos;
  p.strBytes = bytes;
}

function parseObject(p: Parser): void {
  const buf = p.buf;
  const len = p.len;
  p.objCount++;
  p.pos++;
  skipWs(p);
  if (p.pos < len && buf[p.pos] === 125) {
    p.pos++;
    return;
  }
  while (p.pos < len) {
    skipWs(p);
    parseString(p);
    skipWs(p);
    if (p.pos < len && buf[p.pos] === 58) {
      p.pos++;
    }
    parseValue(p);
    skipWs(p);
    if (p.pos < len && buf[p.pos] === 44) {
      p.pos++;
    } else if (p.pos < len && buf[p.pos] === 125) {
      p.pos++;
      return;
    } else {
      return;
    }
  }
}

function parseArray(p: Parser): void {
  const buf = p.buf;
  const len = p.len;
  p.pos++;
  skipWs(p);
  if (p.pos < len && buf[p.pos] === 93) {
    p.pos++;
    return;
  }
  while (p.pos < len) {
    parseValue(p);
    skipWs(p);
    if (p.pos < len && buf[p.pos] === 44) {
      p.pos++;
    } else if (p.pos < len && buf[p.pos] === 93) {
      p.pos++;
      return;
    } else {
      return;
    }
  }
}

function parseNumber(p: Parser): void {
  const buf = p.buf;
  const len = p.len;
  let pos = p.pos;
  let sign = 1;
  if (pos < len && buf[pos] === 45) {
    sign = -1;
    pos++;
  }
  let iv = 0;
  while (pos < len) {
    const c = buf[pos];
    if (c >= 48 && c <= 57) {
      iv = iv * 10 + (c - 48);
      pos++;
    } else {
      break;
    }
  }
  if (pos < len && buf[pos] === 46) {
    pos++;
    let frac = 0;
    let digits = 0;
    while (pos < len) {
      const c = buf[pos];
      if (c >= 48 && c <= 57) {
        if (digits < 2) {
          frac = frac * 10 + (c - 48);
          digits++;
        }
        pos++;
      } else {
        break;
      }
    }
    while (digits < 2) {
      frac *= 10;
      digits++;
    }
    p.decSum += sign * (iv * 100 + frac);
  } else {
    p.intSum += sign * iv;
  }
  p.pos = pos;
}

function parseValue(p: Parser): void {
  skipWs(p);
  if (p.pos >= p.len) {
    return;
  }
  const c = p.buf[p.pos];
  if (c === 123) {
    parseObject(p);
  } else if (c === 91) {
    parseArray(p);
  } else if (c === 34) {
    parseString(p);
  } else if (c === 116) {
    p.trueCount++;
    p.pos += 4;
  } else if (c === 102) {
    p.pos += 5;
  } else if (c === 110) {
    p.pos += 4;
  } else {
    parseNumber(p);
  }
}

const enc = new TextEncoder();
const S_ID = enc.encode('{"id":');
const S_TRUE = enc.encode(',"active":true,"score":');
const S_FALSE = enc.encode(',"active":false,"score":');
const S_ALPHA = enc.encode(',"tags":["alpha",');
const S_GAMMA = enc.encode(',"tags":["gamma",');
const S_BETA = enc.encode('"beta"],"meta":{"x":');
const S_DELTA = enc.encode('"delta"],"meta":{"x":');
const S_Y = enc.encode(',"y":');
const S_END = enc.encode("}}");
const NUM_TMP = new Uint8Array(32);

function appendBytes(dst: Uint8Array, pos: number, src: Uint8Array): number {
  dst.set(src, pos);
  return pos + src.length;
}

function appendInt(dst: Uint8Array, pos: number, v: number): number {
  if (v < 0) {
    dst[pos++] = 45;
    v = -v;
  }
  let n = 0;
  if (v === 0) {
    NUM_TMP[n++] = 48;
  } else {
    while (v > 0) {
      NUM_TMP[n++] = 48 + (v % 10);
      v = Math.trunc(v / 10);
    }
  }
  while (n > 0) {
    dst[pos++] = NUM_TMP[--n];
  }
  return pos;
}

const COUNT = 100_000;
const buf = new Uint8Array(COUNT * 128 + 64);
let pos = 0;
buf[pos++] = 91;
for (let i = 0; i < COUNT; i++) {
  if (i > 0) {
    buf[pos++] = 44;
  }
  pos = appendBytes(buf, pos, S_ID);
  pos = appendInt(buf, pos, i);
  pos = appendBytes(buf, pos, i % 3 !== 0 ? S_TRUE : S_FALSE);
  pos = appendInt(buf, pos, (i * 17) % 1000);
  buf[pos++] = 46;
  const frac = (i * 31) % 100;
  if (frac < 10) {
    buf[pos++] = 48;
  }
  pos = appendInt(buf, pos, frac);
  pos = appendBytes(buf, pos, (i & 1) === 0 ? S_ALPHA : S_GAMMA);
  pos = appendBytes(buf, pos, (i & 2) === 0 ? S_BETA : S_DELTA);
  pos = appendInt(buf, pos, (i * 13) % 500);
  pos = appendBytes(buf, pos, S_Y);
  pos = appendInt(buf, pos, -((i * 7) % 500));
  pos = appendBytes(buf, pos, S_END);
}
buf[pos++] = 93;

const parser: Parser = {
  buf,
  len: pos,
  pos: 0,
  objCount: 0,
  strBytes: 0,
  intSum: 0,
  decSum: 0,
  trueCount: 0,
};
parseValue(parser);

console.log(
  `RESULT=${parser.objCount}:${parser.strBytes}:${parser.intSum}:${parser.decSum}:${parser.trueCount}`,
);
