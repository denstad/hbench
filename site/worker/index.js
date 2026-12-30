// Cloudflare Worker for langbench.org: serves static benchmark assets
// alongside open read-only JSON endpoints and a RESULT= parity verifier.

const MAX_VERIFY_BYTES = 32 * 1024;

function jsonResponse(payload, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "GET, POST, OPTIONS",
      "access-control-allow-headers": "content-type",
      ...extraHeaders,
    },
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

    if (request.method === "OPTIONS" && url.pathname.startsWith("/api/")) {
      return new Response(null, {
        status: 204,
        headers: {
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
        build: "12-29-26",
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

      const data = await loadDataset(request, env);
      const expectedById = new Map(data.workloads.map((w) => [w.id, w.expected_result]));
      const results = [];
      let passed = 0;
      let failed = 0;

      for (const [wid, actualRaw] of Object.entries(outputs)) {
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

    return env.ASSETS.fetch(request);
  },
};
