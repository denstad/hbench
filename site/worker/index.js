// Cloudflare Worker for langbench.org: serves static benchmark assets with
// strict security headers alongside read-only JSON endpoints and a RESULT= parity verifier.

const MAX_VERIFY_BYTES = 32 * 1024;
const MAX_VERIFY_KEYS = 64;

const BASE_SECURITY_HEADERS = {
  "strict-transport-security": "max-age=31536000; includeSubDomains",
  "x-content-type-options": "nosniff",
  "x-frame-options": "DENY",
  "referrer-policy": "strict-origin-when-cross-origin",
  "permissions-policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
  "cross-origin-opener-policy": "same-origin",
};

const PAGE_CSP = [
  "default-src 'self'",
  "script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval'",
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
  "font-src 'self' https://fonts.gstatic.com",
  "img-src 'self' data:",
  "connect-src 'self'",
  "object-src 'none'",
  "base-uri 'self'",
  "frame-ancestors 'none'",
  "form-action 'self' https://github.com",
].join("; ");

const SVG_CSP = "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; frame-ancestors 'none'";
const API_CSP = "default-src 'none'; frame-ancestors 'none'";

function jsonResponse(payload, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      ...BASE_SECURITY_HEADERS,
      "content-security-policy": API_CSP,
      "content-type": "application/json; charset=utf-8",
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "GET, POST, OPTIONS",
      "access-control-allow-headers": "content-type",
      ...extraHeaders,
    },
  });
}

function withAssetHeaders(resp, pathname) {
  const headers = new Headers(resp.headers);
  for (const [k, v] of Object.entries(BASE_SECURITY_HEADERS)) {
    headers.set(k, v);
  }
  const ct = (headers.get("content-type") || "").toLowerCase();
  if (ct.includes("image/svg+xml")) {
    headers.set("content-security-policy", SVG_CSP);
  } else if (ct.includes("text/html")) {
    headers.set("content-security-policy", PAGE_CSP);
  } else {
    headers.set("content-security-policy", API_CSP);
  }

  if (resp.status === 200) {
    if (pathname.startsWith("/_astro/") || (pathname.startsWith("/archive/v") && !pathname.endsWith("/"))) {
      headers.set("cache-control", "public, max-age=31536000, immutable");
    } else if (pathname.startsWith("/wasm/") || pathname.startsWith("/logos/")) {
      headers.set("cache-control", "public, max-age=86400");
    } else if (pathname === "/data.json" || pathname === "/archive/manifest.json") {
      headers.set("cache-control", "public, max-age=300");
    }
  }

  return new Response(resp.body, {
    status: resp.status,
    statusText: resp.statusText,
    headers,
  });
}

async function loadDataset(request, env) {
  const assetUrl = new URL("/data.json", request.url);
  const resp = await env.ASSETS.fetch(new Request(assetUrl.toString(), { method: "GET" }));
  if (!resp.ok) {
    throw new Error(`Failed to load /data.json: HTTP ${resp.status}`);
  }
  return await resp.json();
}

async function readBoundedText(request, maxBytes) {
  const contentLength = Number(request.headers.get("content-length") || "0");
  if (Number.isFinite(contentLength) && contentLength > maxBytes) {
    return { error: "Payload too large", status: 413 };
  }
  if (!request.body) {
    return { text: "" };
  }
  const reader = request.body.getReader();
  const chunks = [];
  let total = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      return { error: "Payload too large", status: 413 };
    }
    chunks.push(value);
  }
  const combined = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    combined.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return { text: new TextDecoder("utf-8").decode(combined) };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    try {
      if (request.method === "OPTIONS" && url.pathname.startsWith("/api/")) {
        return new Response(null, {
          status: 204,
          headers: {
            ...BASE_SECURITY_HEADERS,
            "access-control-allow-origin": "*",
            "access-control-allow-methods": "GET, POST, OPTIONS",
            "access-control-allow-headers": "content-type",
          },
        });
      }

      if (url.pathname === "/api/health") {
        console.log(JSON.stringify({ event: "health_check", colo: request.cf?.colo || "EDGE" }));
        return jsonResponse({
          ok: true,
          domain: "langbench.org",
          build: "12-30-26",
          runtime: "cloudflare-workers",
          colo: request.cf?.colo || "EDGE",
          timestamp: new Date().toISOString(),
        });
      }

      if (url.pathname === "/api/results") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        console.log(JSON.stringify({ event: "api_results", languages: data.languages.length, workloads: data.workloads.length }));
        return jsonResponse(data, 200, { "cache-control": "public, max-age=300" });
      }

      if (url.pathname === "/api/languages") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        return jsonResponse(
          { ok: true, count: data.languages.length, run: data.run, languages: data.languages },
          200,
          { "cache-control": "public, max-age=300" }
        );
      }

      if (url.pathname === "/api/workloads") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        return jsonResponse(
          { ok: true, count: data.workloads.length, workloads: data.workloads },
          200,
          { "cache-control": "public, max-age=300" }
        );
      }

      if (url.pathname === "/api/expected") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        const expected = {};
        for (const w of data.workloads) {
          expected[w.id] = w.expected_result;
        }
        return jsonResponse({ ok: true, count: data.workloads.length, expected }, 200, {
          "cache-control": "public, max-age=300",
        });
      }

      if (url.pathname === "/api/memory") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        return jsonResponse({ ok: true, memory: data.memory || null }, 200, {
          "cache-control": "public, max-age=300",
        });
      }

      if (url.pathname === "/api/conciseness") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const data = await loadDataset(request, env);
        return jsonResponse({ ok: true, conciseness: data.conciseness || null }, 200, {
          "cache-control": "public, max-age=300",
        });
      }

      if (url.pathname === "/api/archive") {
        if (request.method !== "GET") {
          return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
        }
        const manifestUrl = new URL("/archive/manifest.json", request.url);
        const resp = await env.ASSETS.fetch(new Request(manifestUrl.toString(), { method: "GET" }));
        if (!resp.ok) {
          return jsonResponse({ ok: false, error: "Archive manifest unavailable" }, 404);
        }
        const manifest = await resp.json();
        return jsonResponse({ ok: true, ...manifest }, 200, {
          "cache-control": "public, max-age=300",
        });
      }

      if (url.pathname === "/api/verify-parity") {
        if (request.method !== "POST") {
          return jsonResponse({ ok: false, error: "Use POST with JSON body { outputs: { <workload>: 'RESULT=...' } }" }, 405);
        }
        const read = await readBoundedText(request, MAX_VERIFY_BYTES);
        if (read.error) {
          return jsonResponse({ ok: false, error: read.error }, read.status);
        }
        let body;
        try {
          body = JSON.parse(read.text || "{}");
        } catch (_) {
          return jsonResponse({ ok: false, error: "Invalid JSON payload" }, 400);
        }
        const outputs = body && typeof body.outputs === "object" && !Array.isArray(body.outputs) ? body.outputs : null;
        if (!outputs) {
          return jsonResponse({ ok: false, error: "Body must contain an 'outputs' object mapping workload IDs to RESULT= strings" }, 400);
        }
        const entries = Object.entries(outputs);
        if (entries.length > MAX_VERIFY_KEYS) {
          return jsonResponse({ ok: false, error: `Too many workload entries (max ${MAX_VERIFY_KEYS})` }, 400);
        }

        const data = await loadDataset(request, env);
        const expectedById = new Map(data.workloads.map((w) => [w.id, w.expected_result]));
        const results = [];
        let passed = 0;
        let failed = 0;

        for (const [wid, actualRaw] of entries) {
          const expectedVal = expectedById.get(wid);
          const actual = typeof actualRaw === "string" ? actualRaw.trim() : "";
          if (!expectedVal) {
            failed += 1;
            results.push({ workload: wid, status: "unknown_workload", expected: null, actual });
            continue;
          }
          const match = actual === expectedVal;
          if (match) passed += 1;
          else failed += 1;
          results.push({
            workload: wid,
            status: match ? "pass" : "mismatch",
            expected: expectedVal,
            actual,
          });
        }

        console.log(JSON.stringify({ event: "verify_parity", checked: results.length, passed, failed }));
        return jsonResponse({
          ok: failed === 0 && results.length > 0,
          checked: results.length,
          passed,
          failed,
          results,
        });
      }

      const assetResp = await env.ASSETS.fetch(request);
      return withAssetHeaders(assetResp, url.pathname);
    } catch (err) {
      console.error(JSON.stringify({ event: "worker_error", path: url.pathname, message: String(err?.message || err) }));
      if (url.pathname.startsWith("/api/")) {
        return jsonResponse({ ok: false, error: "Internal server error" }, 500);
      }
      return new Response("Internal Server Error", {
        status: 500,
        headers: {
          ...BASE_SECURITY_HEADERS,
          "content-security-policy": API_CSP,
          "content-type": "text/plain; charset=utf-8",
        },
      });
    }
  },
};
