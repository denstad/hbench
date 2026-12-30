import 'dart:typed_data';

const int _opChar = 0;
const int _opRange = 1;
const int _opAny = 2;
const int _opSplit = 3;
const int _opJmp = 4;
const int _opMatch = 5;

const int _numStates = 29;
const int _numLines = 400000;
const int _lineLen = 64;

final Uint8List _progOp = Uint8List.fromList(<int>[
  _opSplit, _opAny, _opJmp,
  _opSplit, _opChar, _opChar, _opChar, _opJmp, _opChar, _opChar, _opChar, _opChar,
  _opRange, _opSplit,
  _opChar,
  _opRange, _opSplit,
  _opSplit, _opChar, _opChar, _opJmp, _opChar, _opChar,
  _opSplit, _opRange, _opJmp, _opRange, _opSplit,
  _opMatch,
]);

final Uint8List _progC1 = Uint8List.fromList(<int>[
  0, 0, 0,
  0, 101, 114, 114, 0, 119, 97, 114, 110,
  48, 0,
  58,
  97, 0,
  0, 100, 120, 0, 118, 107,
  0, 48, 0, 97, 0,
  0,
]);

final Uint8List _progC2 = Uint8List.fromList(<int>[
  0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  57, 0,
  0,
  122, 0,
  0, 0, 0, 0, 0, 0,
  0, 57, 0, 102, 0,
  0,
]);

final Uint16List _progX = Uint16List.fromList(<int>[
  3, 0, 0,
  4, 0, 0, 0, 12, 0, 0, 0, 0,
  0, 12,
  0,
  0, 15,
  18, 0, 0, 23, 0, 0,
  24, 0, 27, 0, 23,
  0,
]);

final Uint16List _progY = Uint16List.fromList(<int>[
  1, 0, 0,
  8, 0, 0, 0, 0, 0, 0, 0, 0,
  0, 14,
  0,
  0, 17,
  21, 0, 0, 0, 0, 0,
  26, 0, 0, 0, 28,
  0,
]);

String u64Str(int x) =>
    x >= 0 ? '$x' : BigInt.from(x).toUnsigned(64).toString();

int _umod(int x, int m) {
  if (x >= 0) return x % m;
  final int r = (((x >>> 1) % m) << 1) + (x & 1);
  return r >= m ? r - m : r;
}

class NfaEngine {
  final Uint32List visited = Uint32List(_numStates);
  final Uint16List cur = Uint16List(_numStates);
  final Uint16List nxt = Uint16List(_numStates);
  final Uint16List stack = Uint16List(64);
  int gen = 0;

  int _addState(Uint16List list, int len, int curGen, int pc) {
    final Uint16List stk = stack;
    final Uint32List vis = visited;
    final Uint8List ops = _progOp;
    final Uint16List px = _progX;
    final Uint16List py = _progY;
    int sp = 0;
    stk[sp++] = pc;
    while (sp > 0) {
      final int s = stk[--sp];
      if (vis[s] == curGen) continue;
      vis[s] = curGen;
      final int op = ops[s];
      if (op == _opSplit) {
        stk[sp++] = py[s];
        stk[sp++] = px[s];
      } else if (op == _opJmp) {
        stk[sp++] = px[s];
      } else {
        list[len++] = s;
      }
    }
    return len;
  }

  bool match(Uint8List line, int len) {
    final Uint8List ops = _progOp;
    final Uint8List c1 = _progC1;
    final Uint8List c2 = _progC2;
    Uint16List curList = cur;
    Uint16List nxtList = nxt;
    int curGen = ++gen;
    int curLen = _addState(curList, 0, curGen, 0);

    for (int i = 0; i < len; i++) {
      final int ch = line[i];
      int nxtLen = 0;
      curGen = ++gen;
      for (int k = 0; k < curLen; k++) {
        final int s = curList[k];
        final int op = ops[s];
        if (op == _opMatch) {
          return true;
        } else if (op == _opChar) {
          if (ch == c1[s]) nxtLen = _addState(nxtList, nxtLen, curGen, s + 1);
        } else if (op == _opRange) {
          if (ch >= c1[s] && ch <= c2[s]) {
            nxtLen = _addState(nxtList, nxtLen, curGen, s + 1);
          }
        } else if (op == _opAny) {
          nxtLen = _addState(nxtList, nxtLen, curGen, s + 1);
        }
      }
      final Uint16List tmp = curList;
      curList = nxtList;
      nxtList = tmp;
      curLen = nxtLen;
      if (curLen == 0) return false;
    }

    for (int k = 0; k < curLen; k++) {
      if (ops[curList[k]] == _opMatch) return true;
    }
    return false;
  }
}

void main() {
  final Uint8List line = Uint8List(_lineLen);
  final NfaEngine nfa = NfaEngine();
  final Uint8List hex = Uint8List.fromList('0123456789abcdef'.codeUnits);

  int rng = 0xCAFEBABE12345678;
  int nextRng() {
    rng += 0x9E3779B97F4A7C15;
    int z = rng;
    z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
    z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
    return z ^ (z >>> 31);
  }

  int matches = 0;
  int checksum = 0xCBF29CE484222325;

  for (int idx = 0; idx < _numLines; idx++) {
    final int r0 = nextRng();
    final int r1 = nextRng();
    for (int i = 0; i < _lineLen; i++) {
      line[i] = 97 + _umod(r0 + i * 7 + idx, 26);
    }

    int pos = r0 & 31;
    final int kind = (r0 >>> 8) & 7;
    if (kind < 5) {
      if ((kind & 1) == 0) {
        line[pos++] = 101;
        line[pos++] = 114;
        line[pos++] = 114;
      } else {
        line[pos++] = 119;
        line[pos++] = 97;
        line[pos++] = 114;
        line[pos++] = 110;
      }
      line[pos++] = 48 + _umod(r1, 10);
      line[pos++] = 48 + ((r1 >>> 4) % 10);
      line[pos++] = (kind == 4) ? 95 : 58;
      line[pos++] = 115;
      line[pos++] = 104;
      line[pos++] = 100;
      if ((r1 & 3) == 0) {
        line[pos++] = 100;
        line[pos++] = 120;
      } else if ((r1 & 3) == 1) {
        line[pos++] = 118;
        line[pos++] = 107;
      } else {
        line[pos++] = 103;
        line[pos++] = 108;
      }
      line[pos++] = hex[(r1 >>> 8) & 15];
      line[pos++] = hex[(r1 >>> 12) & 15];
    }

    if (nfa.match(line, _lineLen)) {
      matches++;
      checksum = (checksum ^ idx) * 1099511628211;
    }
  }

  print('RESULT=$matches:${u64Str(checksum)}');
}
