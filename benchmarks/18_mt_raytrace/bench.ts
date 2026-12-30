import { Worker, isMainThread, workerData } from "node:worker_threads";

const WIDTH = 1024;
const HEIGHT = 1024;
const AA = 4;
const THREADS = 16;

interface WorkerInput {
  tid: number;
  rrSab: SharedArrayBuffer;
  rgSab: SharedArrayBuffer;
  rbSab: SharedArrayBuffer;
}

const SPHERE_CX = new Float64Array([0.0, -2.1, 2.0, -0.8, 1.1, -1.2]);
const SPHERE_CY = new Float64Array([0.0, -0.2, 0.1, 1.2, -0.4, -0.55]);
const SPHERE_CZ = new Float64Array([-4.5, -5.2, -5.0, -6.2, -3.2, -3.4]);
const SPHERE_R2 = new Float64Array([1.0, 0.64, 0.81, 0.49, 0.2025, 0.1225]);
const SPHERE_INV_R = new Float64Array([1.0, 1.0 / 0.8, 1.0 / 0.9, 1.0 / 0.7, 1.0 / 0.45, 1.0 / 0.35]);
const SPHERE_CR = new Float64Array([0.9, 0.2, 0.2, 0.95, 0.85, 0.25]);
const SPHERE_CG = new Float64Array([0.25, 0.85, 0.45, 0.85, 0.3, 0.9]);
const SPHERE_CB = new Float64Array([0.2, 0.3, 0.95, 0.2, 0.9, 0.9]);
const SPHERE_REFL = new Float64Array([0.35, 0.25, 0.45, 0.3, 0.5, 0.4]);

let hitT = 0.0;
let hitNx = 0.0;
let hitNy = 0.0;
let hitNz = 0.0;
let hitCr = 0.0;
let hitCg = 0.0;
let hitCb = 0.0;
let hitRefl = 0.0;

function intersectScene(
  rox: number,
  roy: number,
  roz: number,
  rdx: number,
  rdy: number,
  rdz: number,
): boolean {
  let bestT = 1e30;
  let hit = false;

  for (let i = 0; i < 6; i++) {
    const ocx = rox - SPHERE_CX[i];
    const ocy = roy - SPHERE_CY[i];
    const ocz = roz - SPHERE_CZ[i];
    const b = ocx * rdx + ocy * rdy + ocz * rdz;
    const c = ocx * ocx + ocy * ocy + ocz * ocz - SPHERE_R2[i];
    const disc = b * b - c;
    if (disc > 0.0) {
      const s = Math.sqrt(disc);
      let t = -b - s;
      if (t < 1e-4) {
        t = -b + s;
      }
      if (t > 1e-4 && t < bestT) {
        bestT = t;
        const px = rox + rdx * t;
        const py = roy + rdy * t;
        const pz = roz + rdz * t;
        const invR = SPHERE_INV_R[i];
        hitNx = (px - SPHERE_CX[i]) * invR;
        hitNy = (py - SPHERE_CY[i]) * invR;
        hitNz = (pz - SPHERE_CZ[i]) * invR;
        hitCr = SPHERE_CR[i];
        hitCg = SPHERE_CG[i];
        hitCb = SPHERE_CB[i];
        hitRefl = SPHERE_REFL[i];
        hit = true;
      }
    }
  }

  if (rdy < -1e-6 || rdy > 1e-6) {
    const t = (-1.0 - roy) / rdy;
    if (t > 1e-4 && t < bestT) {
      bestT = t;
      const px = rox + rdx * t;
      const pz = roz + rdz * t;
      const cx = Math.floor(px * 1.5) | 0;
      const cz = Math.floor(pz * 1.5) | 0;
      const chk = (cx + cz) & 1;
      hitNx = 0.0;
      hitNy = 1.0;
      hitNz = 0.0;
      if (chk !== 0) {
        hitCr = 0.85;
        hitCg = 0.85;
        hitCb = 0.85;
      } else {
        hitCr = 0.2;
        hitCg = 0.22;
        hitCb = 0.26;
      }
      hitRefl = 0.2;
      hit = true;
    }
  }

  hitT = bestT;
  return hit;
}

function inShadow(
  px: number,
  py: number,
  pz: number,
  ldx: number,
  ldy: number,
  ldz: number,
  maxD: number,
): boolean {
  for (let i = 0; i < 6; i++) {
    const ocx = px - SPHERE_CX[i];
    const ocy = py - SPHERE_CY[i];
    const ocz = pz - SPHERE_CZ[i];
    const b = ocx * ldx + ocy * ldy + ocz * ldz;
    const c = ocx * ocx + ocy * ocy + ocz * ocz - SPHERE_R2[i];
    const disc = b * b - c;
    if (disc > 0.0) {
      const s = Math.sqrt(disc);
      const t = -b - s;
      if (t > 1e-4 && t < maxD) {
        return true;
      }
    }
  }
  return false;
}

let trR = 0.0;
let trG = 0.0;
let trB = 0.0;

function traceRay(
  rox: number,
  roy: number,
  roz: number,
  rdx: number,
  rdy: number,
  rdz: number,
): void {
  let accR = 0.0;
  let accG = 0.0;
  let accB = 0.0;
  let weight = 1.0;

  for (let bounce = 0; bounce < 4; bounce++) {
    if (!intersectScene(rox, roy, roz, rdx, rdy, rdz)) {
      const sky = 0.5 * (rdy + 1.0);
      accR += (0.15 + 0.35 * sky) * weight;
      accG += (0.25 + 0.45 * sky) * weight;
      accB += (0.45 + 0.5 * sky) * weight;
      break;
    }

    const t = hitT;
    const nx = hitNx;
    const ny = hitNy;
    const nz = hitNz;
    const cr = hitCr;
    const cg = hitCg;
    const cb = hitCb;
    const refl = hitRefl;

    const px = rox + rdx * t;
    const py = roy + rdy * t;
    const pz = roz + rdz * t;

    const tolx = 4.0 - px;
    const toly = 6.0 - py;
    const tolz = -1.0 - pz;
    const ldist = Math.sqrt(tolx * tolx + toly * toly + tolz * tolz);
    const invLd = 1.0 / ldist;
    const ldx = tolx * invLd;
    const ldy = toly * invLd;
    const ldz = tolz * invLd;

    let diff = 0.0;
    let spec = 0.0;
    if (!inShadow(px + nx * 1e-4, py + ny * 1e-4, pz + nz * 1e-4, ldx, ldy, ldz, ldist)) {
      const ndl = nx * ldx + ny * ldy + nz * ldz;
      if (ndl > 0.0) {
        diff = ndl;
        const hx = ldx - rdx;
        const hy = ldy - rdy;
        const hz = ldz - rdz;
        const invH = 1.0 / Math.sqrt(hx * hx + hy * hy + hz * hz);
        const ndh = nx * (hx * invH) + ny * (hy * invH) + nz * (hz * invH);
        if (ndh > 0.0) {
          const p2 = ndh * ndh;
          const p4 = p2 * p2;
          const p8 = p4 * p4;
          const p16 = p8 * p8;
          spec = p16 * p16 * 0.6;
        }
      }
    }

    const shade = 0.14 + 0.86 * diff;
    const wLocal = weight * (1.0 - refl);
    accR += (cr * shade + spec) * wLocal;
    accG += (cg * shade + spec) * wLocal;
    accB += (cb * shade + spec) * wLocal;
    weight *= refl;
    if (weight < 0.01) {
      break;
    }

    const rdn = rdx * nx + rdy * ny + rdz * nz;
    const rx = rdx - nx * (2.0 * rdn);
    const ry = rdy - ny * (2.0 * rdn);
    const rz = rdz - nz * (2.0 * rdn);
    const invR = 1.0 / Math.sqrt(rx * rx + ry * ry + rz * rz);
    rdx = rx * invR;
    rdy = ry * invR;
    rdz = rz * invR;
    rox = px + nx * 1e-4;
    roy = py + ny * 1e-4;
    roz = pz + nz * 1e-4;
  }

  trR = accR;
  trG = accG;
  trB = accB;
}

if (isMainThread) {
  const byteLen = HEIGHT * Float64Array.BYTES_PER_ELEMENT;
  const rrSab = new SharedArrayBuffer(byteLen);
  const rgSab = new SharedArrayBuffer(byteLen);
  const rbSab = new SharedArrayBuffer(byteLen);
  const url = new URL(import.meta.url);

  const promises: Promise<void>[] = [];
  for (let t = 0; t < THREADS; t++) {
    promises.push(
      new Promise<void>((resolve, reject) => {
        const w = new Worker(url, {
          workerData: { tid: t, rrSab, rgSab, rbSab } as WorkerInput,
        });
        w.on("error", reject);
        w.on("exit", (code) => {
          if (code !== 0) {
            reject(new Error(`worker exited with code ${code}`));
          } else {
            resolve();
          }
        });
      }),
    );
  }

  await Promise.all(promises);

  const rr = new Float64Array(rrSab);
  const rg = new Float64Array(rgSab);
  const rb = new Float64Array(rbSab);

  let sumR = 0.0;
  let sumG = 0.0;
  let sumB = 0.0;
  for (let y = 0; y < HEIGHT; y++) {
    sumR += rr[y];
    sumG += rg[y];
    sumB += rb[y];
  }

  const qr = Math.trunc(sumR * 100.0 + 0.5);
  const qg = Math.trunc(sumG * 100.0 + 0.5);
  const qb = Math.trunc(sumB * 100.0 + 0.5);
  console.log(`RESULT=${qr}:${qg}:${qb}`);
} else {
  const { tid, rrSab, rgSab, rbSab } = workerData as WorkerInput;
  const rowR = new Float64Array(rrSab);
  const rowG = new Float64Array(rgSab);
  const rowB = new Float64Array(rbSab);
  const invAA = 1.0 / (AA * AA);

  for (let y = tid; y < HEIGHT; y += THREADS) {
    let rr = 0.0;
    let rg = 0.0;
    let rb = 0.0;
    for (let x = 0; x < WIDTH; x++) {
      let pr = 0.0;
      let pg = 0.0;
      let pb = 0.0;
      for (let sy = 0; sy < AA; sy++) {
        const v = 1.0 - (2.0 * (y + (sy + 0.5) / AA)) / HEIGHT;
        for (let sx = 0; sx < AA; sx++) {
          const u = (2.0 * (x + (sx + 0.5) / AA)) / WIDTH - 1.0;
          const inv = 1.0 / Math.sqrt(u * u + v * v + 1.6 * 1.6);
          traceRay(0.0, 0.35, 1.2, u * inv, v * inv, -1.6 * inv);
          pr += trR > 1.0 ? 1.0 : trR < 0.0 ? 0.0 : trR;
          pg += trG > 1.0 ? 1.0 : trG < 0.0 ? 0.0 : trG;
          pb += trB > 1.0 ? 1.0 : trB < 0.0 ? 0.0 : trB;
        }
      }
      rr += pr * invAA;
      rg += pg * invAA;
      rb += pb * invAA;
    }
    rowR[y] = rr;
    rowG[y] = rg;
    rowB[y] = rb;
  }
}
