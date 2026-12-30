import 'dart:typed_data';

class JsonParser {
  final Uint8List buf;
  final int len;
  int pos = 0;
  int objCount = 0;
  int strBytes = 0;
  int intSum = 0;
  int decSum = 0;
  int trueCount = 0;

  JsonParser(this.buf, this.len);

  void skipWs() {
    while (pos < len) {
      final int c = buf[pos];
      if (c == 32 || c == 10 || c == 13 || c == 9) {
        pos++;
      } else {
        break;
      }
    }
  }

  void parseString() {
    pos++;
    while (pos < len) {
      final int c = buf[pos++];
      if (c == 34) return;
      if (c == 92 && pos < len) {
        pos++;
        strBytes++;
      } else {
        strBytes++;
      }
    }
  }

  void parseObject() {
    objCount++;
    pos++;
    skipWs();
    if (pos < len && buf[pos] == 125) {
      pos++;
      return;
    }
    while (pos < len) {
      skipWs();
      parseString();
      skipWs();
      if (pos < len && buf[pos] == 58) pos++;
      parseValue();
      skipWs();
      if (pos < len && buf[pos] == 44) {
        pos++;
      } else if (pos < len && buf[pos] == 125) {
        pos++;
        return;
      } else {
        return;
      }
    }
  }

  void parseArray() {
    pos++;
    skipWs();
    if (pos < len && buf[pos] == 93) {
      pos++;
      return;
    }
    while (pos < len) {
      parseValue();
      skipWs();
      if (pos < len && buf[pos] == 44) {
        pos++;
      } else if (pos < len && buf[pos] == 93) {
        pos++;
        return;
      } else {
        return;
      }
    }
  }

  void parseNumber() {
    int sign = 1;
    if (pos < len && buf[pos] == 45) {
      sign = -1;
      pos++;
    }
    int iv = 0;
    while (pos < len) {
      final int c = buf[pos];
      if (c >= 48 && c <= 57) {
        iv = iv * 10 + (c - 48);
        pos++;
      } else {
        break;
      }
    }
    if (pos < len && buf[pos] == 46) {
      pos++;
      int frac = 0;
      int digits = 0;
      while (pos < len) {
        final int c = buf[pos];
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
      decSum += sign * (iv * 100 + frac);
    } else {
      intSum += sign * iv;
    }
  }

  void parseValue() {
    skipWs();
    if (pos >= len) return;
    final int c = buf[pos];
    if (c == 123) {
      parseObject();
    } else if (c == 91) {
      parseArray();
    } else if (c == 34) {
      parseString();
    } else if (c == 116) {
      trueCount++;
      pos += 4;
    } else if (c == 102) {
      pos += 5;
    } else if (c == 110) {
      pos += 4;
    } else {
      parseNumber();
    }
  }
}

Uint8List _ascii(String s) => Uint8List.fromList(s.codeUnits);

int _appendBytes(Uint8List dst, int pos, Uint8List src) {
  final int n = src.length;
  for (int i = 0; i < n; i++) {
    dst[pos++] = src[i];
  }
  return pos;
}

int _appendI64(Uint8List dst, int pos, int v, Uint8List tmp) {
  if (v < 0) {
    dst[pos++] = 45;
    v = -v;
  }
  int n = 0;
  if (v == 0) {
    tmp[n++] = 48;
  } else {
    while (v > 0) {
      tmp[n++] = 48 + (v % 10);
      v ~/= 10;
    }
  }
  while (n > 0) {
    dst[pos++] = tmp[--n];
  }
  return pos;
}

void main() {
  const int count = 100000;
  final Uint8List buf = Uint8List(count * 128 + 64);
  final Uint8List tmp = Uint8List(32);

  final Uint8List sId = _ascii('{"id":');
  final Uint8List sTrue = _ascii(',"active":true,"score":');
  final Uint8List sFalse = _ascii(',"active":false,"score":');
  final Uint8List sAlpha = _ascii(',"tags":["alpha",');
  final Uint8List sGamma = _ascii(',"tags":["gamma",');
  final Uint8List sBeta = _ascii('"beta"],"meta":{"x":');
  final Uint8List sDelta = _ascii('"delta"],"meta":{"x":');
  final Uint8List sY = _ascii(',"y":');
  final Uint8List sEnd = _ascii('}}');

  int pos = 0;
  buf[pos++] = 91;
  for (int i = 0; i < count; i++) {
    if (i > 0) buf[pos++] = 44;
    pos = _appendBytes(buf, pos, sId);
    pos = _appendI64(buf, pos, i, tmp);
    pos = _appendBytes(buf, pos, (i % 3 != 0) ? sTrue : sFalse);
    pos = _appendI64(buf, pos, (i * 17) % 1000, tmp);
    buf[pos++] = 46;
    final int frac = (i * 31) % 100;
    if (frac < 10) buf[pos++] = 48;
    pos = _appendI64(buf, pos, frac, tmp);
    pos = _appendBytes(buf, pos, ((i & 1) == 0) ? sAlpha : sGamma);
    pos = _appendBytes(buf, pos, ((i & 2) == 0) ? sBeta : sDelta);
    pos = _appendI64(buf, pos, (i * 13) % 500, tmp);
    pos = _appendBytes(buf, pos, sY);
    pos = _appendI64(buf, pos, -((i * 7) % 500), tmp);
    pos = _appendBytes(buf, pos, sEnd);
  }
  buf[pos++] = 93;

  final JsonParser p = JsonParser(buf, pos);
  p.parseValue();

  print(
    'RESULT=${p.objCount}:${p.strBytes}:${p.intSum}:${p.decSum}:${p.trueCount}',
  );
}
