import 'dart:math';
import 'dart:typed_data';

class RayTracer {
  static final Float64List _scx = Float64List.fromList(<double>[
    0.0, -2.1, 2.0, -0.8, 1.1, -1.2,
  ]);
  static final Float64List _scy = Float64List.fromList(<double>[
    0.0, -0.2, 0.1, 1.2, -0.4, -0.55,
  ]);
  static final Float64List _scz = Float64List.fromList(<double>[
    -4.5, -5.2, -5.0, -6.2, -3.2, -3.4,
  ]);
  static final Float64List _sr = Float64List.fromList(<double>[
    1.0, 0.8, 0.9, 0.7, 0.45, 0.35,
  ]);
  static final Float64List _scr = Float64List.fromList(<double>[
    0.90, 0.20, 0.20, 0.95, 0.85, 0.25,
  ]);
  static final Float64List _scg = Float64List.fromList(<double>[
    0.25, 0.85, 0.45, 0.85, 0.30, 0.90,
  ]);
  static final Float64List _scb = Float64List.fromList(<double>[
    0.20, 0.30, 0.95, 0.20, 0.90, 0.90,
  ]);
  static final Float64List _srefl = Float64List.fromList(<double>[
    0.35, 0.25, 0.45, 0.30, 0.50, 0.40,
  ]);

  double hitT = 0.0;
  double hitNx = 0.0;
  double hitNy = 0.0;
  double hitNz = 0.0;
  double hitCr = 0.0;
  double hitCg = 0.0;
  double hitCb = 0.0;
  double hitRefl = 0.0;

  double resR = 0.0;
  double resG = 0.0;
  double resB = 0.0;

  bool intersectScene(
    double rox,
    double roy,
    double roz,
    double rdx,
    double rdy,
    double rdz,
  ) {
    double bestT = 1e30;
    bool hit = false;

    for (int i = 0; i < 6; i++) {
      final double cx = _scx[i];
      final double cy = _scy[i];
      final double cz = _scz[i];
      final double r = _sr[i];
      final double ocx = rox - cx;
      final double ocy = roy - cy;
      final double ocz = roz - cz;
      final double b = ocx * rdx + ocy * rdy + ocz * rdz;
      final double c = ocx * ocx + ocy * ocy + ocz * ocz - r * r;
      final double disc = b * b - c;
      if (disc > 0.0) {
        final double s = sqrt(disc);
        double t = -b - s;
        if (t < 1e-4) t = -b + s;
        if (t > 1e-4 && t < bestT) {
          bestT = t;
          final double px = rox + rdx * t;
          final double py = roy + rdy * t;
          final double pz = roz + rdz * t;
          final double invR = 1.0 / r;
          hitNx = (px - cx) * invR;
          hitNy = (py - cy) * invR;
          hitNz = (pz - cz) * invR;
          hitCr = _scr[i];
          hitCg = _scg[i];
          hitCb = _scb[i];
          hitRefl = _srefl[i];
          hit = true;
        }
      }
    }

    if (rdy < -1e-6 || rdy > 1e-6) {
      final double t = (-1.0 - roy) / rdy;
      if (t > 1e-4 && t < bestT) {
        bestT = t;
        final double px = rox + rdx * t;
        final double pz = roz + rdz * t;
        final int cx = (px * 1.5).floor();
        final int cz = (pz * 1.5).floor();
        final int chk = (cx + cz) & 1;
        hitNx = 0.0;
        hitNy = 1.0;
        hitNz = 0.0;
        if (chk != 0) {
          hitCr = 0.85;
          hitCg = 0.85;
          hitCb = 0.85;
        } else {
          hitCr = 0.20;
          hitCg = 0.22;
          hitCb = 0.26;
        }
        hitRefl = 0.20;
        hit = true;
      }
    }

    hitT = bestT;
    return hit;
  }

  bool inShadow(
    double px,
    double py,
    double pz,
    double ldx,
    double ldy,
    double ldz,
    double maxD,
  ) {
    for (int i = 0; i < 6; i++) {
      final double ocx = px - _scx[i];
      final double ocy = py - _scy[i];
      final double ocz = pz - _scz[i];
      final double r = _sr[i];
      final double b = ocx * ldx + ocy * ldy + ocz * ldz;
      final double c = ocx * ocx + ocy * ocy + ocz * ocz - r * r;
      final double disc = b * b - c;
      if (disc > 0.0) {
        final double s = sqrt(disc);
        final double t = -b - s;
        if (t > 1e-4 && t < maxD) return true;
      }
    }
    return false;
  }

  void traceRay(
    double rox,
    double roy,
    double roz,
    double rdx,
    double rdy,
    double rdz,
  ) {
    double accR = 0.0;
    double accG = 0.0;
    double accB = 0.0;
    double weight = 1.0;

    for (int bounce = 0; bounce < 4; bounce++) {
      if (!intersectScene(rox, roy, roz, rdx, rdy, rdz)) {
        final double sky = 0.5 * (rdy + 1.0);
        accR += (0.15 + 0.35 * sky) * weight;
        accG += (0.25 + 0.45 * sky) * weight;
        accB += (0.45 + 0.50 * sky) * weight;
        break;
      }

      final double t = hitT;
      final double nx = hitNx;
      final double ny = hitNy;
      final double nz = hitNz;
      final double px = rox + rdx * t;
      final double py = roy + rdy * t;
      final double pz = roz + rdz * t;

      final double tolX = 4.0 - px;
      final double tolY = 6.0 - py;
      final double tolZ = -1.0 - pz;
      final double ldist = sqrt(tolX * tolX + tolY * tolY + tolZ * tolZ);
      final double invLd = 1.0 / ldist;
      final double ldx = tolX * invLd;
      final double ldy = tolY * invLd;
      final double ldz = tolZ * invLd;

      double diff = 0.0;
      double spec = 0.0;
      if (!inShadow(
        px + nx * 1e-4,
        py + ny * 1e-4,
        pz + nz * 1e-4,
        ldx,
        ldy,
        ldz,
        ldist,
      )) {
        final double ndl = nx * ldx + ny * ldy + nz * ldz;
        if (ndl > 0.0) {
          diff = ndl;
          final double hx = ldx - rdx;
          final double hy = ldy - rdy;
          final double hz = ldz - rdz;
          final double invH = 1.0 / sqrt(hx * hx + hy * hy + hz * hz);
          final double ndh = (nx * hx + ny * hy + nz * hz) * invH;
          if (ndh > 0.0) {
            final double p2 = ndh * ndh;
            final double p4 = p2 * p2;
            final double p8 = p4 * p4;
            final double p16 = p8 * p8;
            spec = p16 * p16 * 0.6;
          }
        }
      }

      final double shade = 0.14 + 0.86 * diff;
      final double refl = hitRefl;
      final double w = weight * (1.0 - refl);
      accR += (hitCr * shade + spec) * w;
      accG += (hitCg * shade + spec) * w;
      accB += (hitCb * shade + spec) * w;

      weight *= refl;
      if (weight < 0.01) break;

      final double rdn2 = 2.0 * (rdx * nx + rdy * ny + rdz * nz);
      final double rx = rdx - nx * rdn2;
      final double ry = rdy - ny * rdn2;
      final double rz = rdz - nz * rdn2;
      final double invR = 1.0 / sqrt(rx * rx + ry * ry + rz * rz);
      rdx = rx * invR;
      rdy = ry * invR;
      rdz = rz * invR;
      rox = px + nx * 1e-4;
      roy = py + ny * 1e-4;
      roz = pz + nz * 1e-4;
    }

    resR = accR;
    resG = accG;
    resB = accB;
  }
}

void main() {
  const int w = 512;
  const int h = 512;
  double sumR = 0.0;
  double sumG = 0.0;
  double sumB = 0.0;
  final RayTracer rt = RayTracer();

  for (int y = 0; y < h; y++) {
    final double v = 1.0 - 2.0 * (y + 0.5) / h;
    for (int x = 0; x < w; x++) {
      final double u = 2.0 * (x + 0.5) / w - 1.0;
      final double inv = 1.0 / sqrt(u * u + v * v + 2.56);
      rt.traceRay(0.0, 0.35, 1.2, u * inv, v * inv, -1.6 * inv);
      final double r = rt.resR > 1.0 ? 1.0 : (rt.resR < 0.0 ? 0.0 : rt.resR);
      final double g = rt.resG > 1.0 ? 1.0 : (rt.resG < 0.0 ? 0.0 : rt.resG);
      final double b = rt.resB > 1.0 ? 1.0 : (rt.resB < 0.0 ? 0.0 : rt.resB);
      sumR += r;
      sumG += g;
      sumB += b;
    }
  }

  final int qr = (sumR * 100.0 + 0.5).truncate();
  final int qg = (sumG * 100.0 + 0.5).truncate();
  final int qb = (sumB * 100.0 + 0.5).truncate();
  print('RESULT=$qr:$qg:$qb');
}
