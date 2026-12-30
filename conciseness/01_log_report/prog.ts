import { readFileSync } from "node:fs";

interface Group {
  errors: number;
  bytes: number;
  sumLat: number;
  lats: number[];
}

interface ServiceSummary {
  service: string;
  count: number;
  errors: number;
  bytes: number;
  min_ms: number;
  avg_ms: number;
  p95_ms: number;
  max_ms: number;
}

const DIGITS = /^[0-9]+$/;

function parseNonNegInt(s: string): number | null {
  if (!DIGITS.test(s)) {
    return null;
  }
  return Number(s);
}

const input = readFileSync(0, "utf8");
const lines = input.split("\n");

let headerSeen = false;
let matched = 0;
let filtered = 0;
let malformed = 0;
const groups = new Map<string, Group>();

for (const raw of lines) {
  const line = raw.trim();
  if (line.length === 0 || line.startsWith("#")) {
    continue;
  }
  if (!headerSeen && line === "ts,env,service,path,status,latency_ms,bytes") {
    headerSeen = true;
    continue;
  }

  const parts = line.split(",");
  if (parts.length !== 7) {
    malformed++;
    continue;
  }

  const ts = parseNonNegInt(parts[0]);
  const env = parts[1];
  const service = parts[2];
  const path = parts[3];
  const status = parseNonNegInt(parts[4]);
  const lat = parseNonNegInt(parts[5]);
  const nbytes = parseNonNegInt(parts[6]);

  if (
    ts === null ||
    env.length === 0 ||
    service.length === 0 ||
    path.length === 0 ||
    status === null ||
    status < 100 ||
    status > 599 ||
    lat === null ||
    nbytes === null
  ) {
    malformed++;
    continue;
  }

  if (env !== "prod" || path === "/health") {
    filtered++;
    continue;
  }

  matched++;
  let g = groups.get(service);
  if (g === undefined) {
    g = { errors: 0, bytes: 0, sumLat: 0, lats: [] };
    groups.set(service, g);
  }
  if (status >= 500) {
    g.errors++;
  }
  g.bytes += nbytes;
  g.sumLat += lat;
  g.lats.push(lat);
}

const services: ServiceSummary[] = [];
for (const [name, g] of groups) {
  g.lats.sort((a, b) => a - b);
  const count = g.lats.length;
  const idx = Math.min(count - 1, Math.max(0, Math.floor((95 * count + 99) / 100) - 1));
  services.push({
    service: name,
    count,
    errors: g.errors,
    bytes: g.bytes,
    min_ms: g.lats[0],
    avg_ms: Math.floor(g.sumLat / count),
    p95_ms: g.lats[idx],
    max_ms: g.lats[count - 1],
  });
}

services.sort((a, b) => {
  if (a.errors !== b.errors) {
    return b.errors - a.errors;
  }
  if (a.p95_ms !== b.p95_ms) {
    return b.p95_ms - a.p95_ms;
  }
  return a.service < b.service ? -1 : a.service > b.service ? 1 : 0;
});

const report = { matched, filtered, malformed, services };
console.log(`RESULT=${JSON.stringify(report)}`);
