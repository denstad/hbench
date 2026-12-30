const PI = 3.141592653589793;
const SOLAR = 4.0 * PI * PI;
const DAYS = 365.24;
const N = 5;

function advance(
  px: Float64Array,
  py: Float64Array,
  pz: Float64Array,
  vx: Float64Array,
  vy: Float64Array,
  vz: Float64Array,
  mass: Float64Array,
  dt: number,
): void {
  for (let i = 0; i < N; i++) {
    const ix = px[i];
    const iy = py[i];
    const iz = pz[i];
    let ivx = vx[i];
    let ivy = vy[i];
    let ivz = vz[i];
    const im = mass[i];
    for (let j = i + 1; j < N; j++) {
      const dx = ix - px[j];
      const dy = iy - py[j];
      const dz = iz - pz[j];
      const dist2 = dx * dx + dy * dy + dz * dz;
      const dist = Math.sqrt(dist2);
      const mag = dt / (dist2 * dist);
      const mj = mass[j] * mag;
      const mi = im * mag;
      ivx -= dx * mj;
      ivy -= dy * mj;
      ivz -= dz * mj;
      vx[j] += dx * mi;
      vy[j] += dy * mi;
      vz[j] += dz * mi;
    }
    vx[i] = ivx;
    vy[i] = ivy;
    vz[i] = ivz;
  }
  for (let i = 0; i < N; i++) {
    px[i] += vx[i] * dt;
    py[i] += vy[i] * dt;
    pz[i] += vz[i] * dt;
  }
}

function energy(
  px: Float64Array,
  py: Float64Array,
  pz: Float64Array,
  vx: Float64Array,
  vy: Float64Array,
  vz: Float64Array,
  mass: Float64Array,
): number {
  let e = 0.0;
  for (let i = 0; i < N; i++) {
    e += 0.5 * mass[i] * (vx[i] * vx[i] + vy[i] * vy[i] + vz[i] * vz[i]);
    for (let j = i + 1; j < N; j++) {
      const dx = px[i] - px[j];
      const dy = py[i] - py[j];
      const dz = pz[i] - pz[j];
      e -= (mass[i] * mass[j]) / Math.sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return e;
}

const px = new Float64Array([
  0.0,
  4.8414314424647209,
  8.34336671824457987,
  12.894369562139131,
  15.3796971148509165,
]);
const py = new Float64Array([
  0.0,
  -1.16032004402742839,
  4.12479856412430479,
  -15.1111514016986312,
  -25.9193146099879641,
]);
const pz = new Float64Array([
  0.0,
  -0.103622044471123109,
  -0.403523417114321381,
  -0.223307578892655734,
  0.179258772950371181,
]);
const vx = new Float64Array([
  0.0,
  0.00166007664274403694 * DAYS,
  -0.00276742510726862411 * DAYS,
  0.00296460137564761618 * DAYS,
  0.00268067772490389322 * DAYS,
]);
const vy = new Float64Array([
  0.0,
  0.00769901118419740425 * DAYS,
  0.00499852801234917238 * DAYS,
  0.0023784717395948095 * DAYS,
  0.00162824170038242295 * DAYS,
]);
const vz = new Float64Array([
  0.0,
  -0.0000690460016972063023 * DAYS,
  0.0000230417297573763929 * DAYS,
  -0.0000296589568540237556 * DAYS,
  -0.000095159225451971587 * DAYS,
]);
const mass = new Float64Array([
  SOLAR,
  0.000954791938424326609 * SOLAR,
  0.000285885980666130812 * SOLAR,
  0.0000436624404335156298 * SOLAR,
  0.0000515138902046611451 * SOLAR,
]);

let momX = 0.0;
let momY = 0.0;
let momZ = 0.0;
for (let i = 0; i < N; i++) {
  momX += vx[i] * mass[i];
  momY += vy[i] * mass[i];
  momZ += vz[i] * mass[i];
}
vx[0] = -momX / SOLAR;
vy[0] = -momY / SOLAR;
vz[0] = -momZ / SOLAR;

for (let step = 0; step < 20_000_000; step++) {
  advance(px, py, pz, vx, vy, vz, mass, 0.01);
}

const e = energy(px, py, pz, vx, vy, vz, mass);
const scaled = Math.trunc(e * 1_000_000_000.0 + (e < 0.0 ? -0.5 : 0.5));
console.log(`RESULT=${scaled}`);
