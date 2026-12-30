import 'dart:convert';
import 'dart:io';

final _digits = RegExp(r'^[0-9]+$');

int? _parseUint(String s) => _digits.hasMatch(s) ? int.tryParse(s) : null;

class _Service {
  final String name;
  int errors = 0;
  int bytes = 0;
  int sumLat = 0;
  final List<int> lats = <int>[];
  int minMs = 0;
  int avgMs = 0;
  int p95Ms = 0;
  int maxMs = 0;

  _Service(this.name);

  void finalize() {
    lats.sort();
    final n = lats.length;
    final idx = ((95 * n + 99) ~/ 100 - 1).clamp(0, n - 1);
    minMs = lats.first;
    avgMs = sumLat ~/ n;
    p95Ms = lats[idx];
    maxMs = lats.last;
  }

  Map<String, Object> toJson() => {
        'service': name,
        'count': lats.length,
        'errors': errors,
        'bytes': bytes,
        'min_ms': minMs,
        'avg_ms': avgMs,
        'p95_ms': p95Ms,
        'max_ms': maxMs,
      };
}

void main() {
  var headerSeen = false;
  var matched = 0;
  var filtered = 0;
  var malformed = 0;
  final byName = <String, _Service>{};

  while (true) {
    final raw = stdin.readLineSync();
    if (raw == null) break;
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    if (!headerSeen && line == 'ts,env,service,path,status,latency_ms,bytes') {
      headerSeen = true;
      continue;
    }

    final fields = line.split(',');
    if (fields.length != 7) {
      malformed++;
      continue;
    }
    final ts = _parseUint(fields[0]);
    final env = fields[1];
    final service = fields[2];
    final path = fields[3];
    final status = _parseUint(fields[4]);
    final lat = _parseUint(fields[5]);
    final nbytes = _parseUint(fields[6]);
    if (ts == null ||
        env.isEmpty ||
        service.isEmpty ||
        path.isEmpty ||
        status == null ||
        status < 100 ||
        status > 599 ||
        lat == null ||
        nbytes == null) {
      malformed++;
      continue;
    }
    if (env != 'prod' || path == '/health') {
      filtered++;
      continue;
    }

    matched++;
    final svc = byName.putIfAbsent(service, () => _Service(service));
    svc.lats.add(lat);
    if (status >= 500) svc.errors++;
    svc.bytes += nbytes;
    svc.sumLat += lat;
  }

  final services = byName.values.toList();
  for (final s in services) {
    s.finalize();
  }
  services.sort((a, b) {
    final e = b.errors.compareTo(a.errors);
    if (e != 0) return e;
    final p = b.p95Ms.compareTo(a.p95Ms);
    if (p != 0) return p;
    return a.name.compareTo(b.name);
  });

  final payload = {
    'matched': matched,
    'filtered': filtered,
    'malformed': malformed,
    'services': [for (final s in services) s.toJson()],
  };
  print('RESULT=${jsonEncode(payload)}');
}
