import 'dart:isolate';
import 'dart:typed_data';

const int _matN = 1024;
const int _threads = 16;

TransferableTypedData _worker(
  TransferableTypedData aPartData,
  Float64List b,
  int rows,
) {
  final Float64List aPart = aPartData.materialize().asFloat64List();
  final Float64List cPart = Float64List(rows * _matN);

  for (int i = 0; i < rows; i++) {
    final int ciOff = i * _matN;
    for (int k = 0; k < _matN; k++) {
      final double aik = aPart[ciOff + k];
      final int bkOff = k * _matN;
      for (int j = 0; j < _matN; j++) {
        cPart[ciOff + j] += aik * b[bkOff + j];
      }
    }
  }

  return TransferableTypedData.fromList(<TypedData>[cPart]);
}

Future<void> main() async {
  const int n = _matN;
  const int nn = n * n;
  const int rowsPer = n ~/ _threads;
  const int chunkElems = rowsPer * n;

  final Float64List a = Float64List(nn);
  final Float64List b = Float64List(nn);

  for (int i = 0; i < n; i++) {
    final int row = i * n;
    for (int j = 0; j < n; j++) {
      a[row + j] = (((i * 131 + j * 17) & 1023) - 512.0) / 512.0;
      b[row + j] = (((i * 37 + j * 97) & 1023) - 512.0) / 512.0;
    }
  }

  final List<Future<TransferableTypedData>> futures =
      List<Future<TransferableTypedData>>.generate(_threads, (int t) {
    final int start = t * chunkElems;
    final Float64List aSlice = a.sublist(start, start + chunkElems);
    final TransferableTypedData aData =
        TransferableTypedData.fromList(<TypedData>[aSlice]);
    return Isolate.run(() => _worker(aData, b, rowsPer));
  });

  final List<TransferableTypedData> results = await Future.wait(futures);
  final List<Float64List> cParts = List<Float64List>.generate(
    _threads,
    (int t) => results[t].materialize().asFloat64List(),
  );

  double trace = 0.0;
  for (int t = 0; t < _threads; t++) {
    final Float64List cPart = cParts[t];
    final int r0 = t * rowsPer;
    for (int i = 0; i < rowsPer; i++) {
      trace += cPart[i * n + r0 + i];
    }
  }

  double sample = 0.0;
  for (int idx = 0; idx < nn; idx += 7) {
    sample += cParts[idx >> 16][idx & 65535];
  }

  final int tr = (trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5)).truncate();
  final int sp = (sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5)).truncate();
  print('RESULT=$tr:$sp');
}
