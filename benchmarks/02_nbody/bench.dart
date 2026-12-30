import 'dart:math';
import 'dart:typed_data';

void advance(
  Float64List px,
  Float64List py,
  Float64List pz,
  Float64List vx,
  Float64List vy,
  Float64List vz,
  Float64List mass,
  int n,
  double dt,
) {
  for (int i = 0; i < n; i++) {
    final double bix = px[i];
    final double biy = py[i];
    final double biz = pz[i];
    double bivx = vx[i];
    double bivy = vy[i];
    double bivz = vz[i];
    final double bim = mass[i];
    for (int j = i + 1; j < n; j++) {
      final double dx = bix - px[j];
      final double dy = biy - py[j];
      final double dz = biz - pz[j];
      final double dist2 = dx * dx + dy * dy + dz * dz;
      final double dist = sqrt(dist2);
      final double mag = dt / (dist2 * dist);
      final double mj = mass[j] * mag;
      final double mi = bim * mag;
      bivx -= dx * mj;
      bivy -= dy * mj;
      bivz -= dz * mj;
      vx[j] += dx * mi;
      vy[j] += dy * mi;
      vz[j] += dz * mi;
    }
    vx[i] = bivx;
    vy[i] = bivy;
    vz[i] = bivz;
  }
  for (int i = 0; i < n; i++) {
    px[i] += vx[i] * dt;
    py[i] += vy[i] * dt;
    pz[i] += vz[i] * dt;
  }
}

double energy(
  Float64List px,
  Float64List py,
  Float64List pz,
  Float64List vx,
  Float64List vy,
  Float64List vz,
  Float64List mass,
  int n,
) {
  double e = 0.0;
  for (int i = 0; i < n; i++) {
    final double bix = px[i];
    final double biy = py[i];
    final double biz = pz[i];
    final double bivx = vx[i];
    final double bivy = vy[i];
    final double bivz = vz[i];
    final double bim = mass[i];
    e += 0.5 * bim * (bivx * bivx + bivy * bivy + bivz * bivz);
    for (int j = i + 1; j < n; j++) {
      final double dx = bix - px[j];
      final double dy = biy - py[j];
      final double dz = biz - pz[j];
      e -= (bim * mass[j]) / sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return e;
}

void main() {
  const double piVal = 3.141592653589793;
  const double solar = 4.0 * piVal * piVal;
  const double days = 365.24;

  final Float64List px = Float64List.fromList(<double>[
    0.0,
    4.8414314424647209,
    8.34336671824457987,
    12.894369562139131,
    15.3796971148509165,
  ]);
  final Float64List py = Float64List.fromList(<double>[
    0.0,
    -1.16032004402742839,
    4.12479856412430479,
    -15.1111514016986312,
    -25.9193146099879641,
  ]);
  final Float64List pz = Float64List.fromList(<double>[
    0.0,
    -0.103622044471123109,
    -0.403523417114321381,
    -0.223307578892655734,
    0.179258772950371181,
  ]);
  final Float64List vx = Float64List.fromList(<double>[
    0.0,
    0.00166007664274403694 * days,
    -0.00276742510726862411 * days,
    0.00296460137564761618 * days,
    0.00268067772490389322 * days,
  ]);
  final Float64List vy = Float64List.fromList(<double>[
    0.0,
    0.00769901118419740425 * days,
    0.00499852801234917238 * days,
    0.0023784717395948095 * days,
    0.00162824170038242295 * days,
  ]);
  final Float64List vz = Float64List.fromList(<double>[
    0.0,
    -0.0000690460016972063023 * days,
    0.0000230417297573763929 * days,
    -0.0000296589568540237556 * days,
    -0.000095159225451971587 * days,
  ]);
  final Float64List mass = Float64List.fromList(<double>[
    solar,
    0.000954791938424326609 * solar,
    0.000285885980666130812 * solar,
    0.0000436624404335156298 * solar,
    0.0000515138902046611451 * solar,
  ]);

  double momX = 0.0;
  double momY = 0.0;
  double momZ = 0.0;
  for (int i = 0; i < 5; i++) {
    momX += vx[i] * mass[i];
    momY += vy[i] * mass[i];
    momZ += vz[i] * mass[i];
  }
  vx[0] = -momX / solar;
  vy[0] = -momY / solar;
  vz[0] = -momZ / solar;

  for (int step = 0; step < 20000000; step++) {
    advance(px, py, pz, vx, vy, vz, mass, 5, 0.01);
  }

  final double e = energy(px, py, pz, vx, vy, vz, mass, 5);
  final int scaled = (e * 1000000000.0 + (e < 0.0 ? -0.5 : 0.5)).truncate();
  print('RESULT=$scaled');
}
