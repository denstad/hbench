(() => {
  const STORAGE_KEY = "langbench_confetti";
  const toggleBtn = document.getElementById("confetti-toggle");
  const schemeMeta = document.querySelector('meta[name="color-scheme"]');
  const darkMq = window.matchMedia ? window.matchMedia("(prefers-color-scheme: dark)") : null;
  const motionMq = window.matchMedia ? window.matchMedia("(prefers-reduced-motion: reduce)") : null;
  const forcedMq = window.matchMedia ? window.matchMedia("(forced-colors: active)") : null;

  if (forcedMq && forcedMq.matches) {
    if (toggleBtn) toggleBtn.hidden = true;
    return;
  }

  let savedPref = null;
  try {
    const v = localStorage.getItem(STORAGE_KEY);
    if (v === "on" || v === "off") savedPref = v;
  } catch (_) {}

  let enabled = savedPref !== null ? savedPref === "on" : !(motionMq && motionMq.matches);

  const canvas = document.createElement("canvas");
  canvas.id = "lb-confetti-canvas";
  canvas.className = "lb-confetti-canvas";
  canvas.setAttribute("aria-hidden", "true");
  document.body.appendChild(canvas);

  const ctx = canvas.getContext && canvas.getContext("2d");
  if (!ctx) return;

  const PALETTE_DARK = ["#F5C542", "#FDE68A", "#E2E8F0", "#38BDF8", "#EC4899", "#A78BFA", "#34D399"];
  const PALETTE_LIGHT = ["#B45309", "#D97706", "#475569", "#0284C7", "#DB2777", "#7C3AED", "#059669"];

  let width = 0;
  let height = 0;
  let dpr = 1;
  let pieces = [];
  let rafId = 0;
  let lastTs = 0;
  let breezeTarget = 0;
  let breeze = 0;

  function isDarkScheme() {
    const c = schemeMeta ? schemeMeta.content : "light dark";
    if (c === "dark") return true;
    if (c === "light") return false;
    return !!(darkMq && darkMq.matches);
  }

  function clamp(v, lo, hi) {
    return Math.min(hi, Math.max(lo, v));
  }

  function createPiece(initialSpread) {
    const depth = 0.35 + Math.random() * 0.65;
    const roll = Math.random();
    const kind = roll < 0.56 ? 0 : roll < 0.80 ? 1 : roll < 0.92 ? 2 : 3;
    const w = kind === 0 ? 5.2 + depth * 4.8 : kind === 1 ? 3.6 + depth * 3.2 : kind === 2 ? 1.7 + depth * 1.8 : 4.0 + depth * 3.4;
    const h = kind === 0 ? 2.5 + depth * 2.0 : w;
    return {
      x: Math.random() * Math.max(width, 320),
      y: initialSpread ? Math.random() * Math.max(height, 320) : -14 - Math.random() * 44,
      w,
      h,
      kind,
      colorIdx: Math.floor(Math.random() * PALETTE_DARK.length),
      vy: 26 + depth * 50,
      vx: (Math.random() - 0.5) * 12,
      swayAmp: 10 + depth * 22,
      swayFreq: 0.5 + Math.random() * 0.95,
      phase: Math.random() * Math.PI * 2,
      rot: Math.random() * Math.PI * 2,
      rotSpeed: (Math.random() < 0.5 ? -1 : 1) * (0.75 + Math.random() * 1.5),
      tilt: Math.random() * Math.PI * 2,
      tiltSpeed: (Math.random() < 0.5 ? -1 : 1) * (1.0 + Math.random() * 1.9),
      alpha: 0.48 + depth * 0.38,
      depth
    };
  }

  function resize() {
    width = window.innerWidth || document.documentElement.clientWidth || 1024;
    height = window.innerHeight || document.documentElement.clientHeight || 768;
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.max(1, Math.floor(width * dpr));
    canvas.height = Math.max(1, Math.floor(height * dpr));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const targetCount = clamp(Math.round(width / 20), 30, 78);
    if (pieces.length < targetCount) {
      while (pieces.length < targetCount) pieces.push(createPiece(true));
    } else if (pieces.length > targetCount) {
      pieces.length = targetCount;
    }
  }

  function drawSparkle(r, color, alpha) {
    const inner = r * 0.28;
    ctx.fillStyle = color;
    ctx.globalAlpha = alpha;
    ctx.beginPath();
    for (let k = 0; k < 8; k++) {
      const ang = (k * Math.PI) / 4;
      const rad = k % 2 === 0 ? r : inner;
      const px = Math.cos(ang) * rad;
      const py = Math.sin(ang) * rad;
      if (k === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.fill();
  }

  function renderFrame(ts) {
    rafId = 0;
    if (!enabled || document.hidden || (forcedMq && forcedMq.matches)) return;
    const dt = lastTs ? Math.min((ts - lastTs) / 1000, 0.05) : 0.016;
    lastTs = ts;
    const tSec = ts * 0.001;

    breeze += (breezeTarget - breeze) * Math.min(1, dt * 2.5);
    const isDark = isDarkScheme();
    const palette = isDark ? PALETTE_DARK : PALETTE_LIGHT;

    ctx.clearRect(0, 0, width, height);

    for (let i = 0; i < pieces.length; i++) {
      const p = pieces[i];
      const drift = Math.sin(tSec * p.swayFreq + p.phase) * p.swayAmp;
      p.x += (p.vx + drift * 0.5 + breeze * p.depth) * dt;
      p.y += p.vy * dt;
      p.rot += p.rotSpeed * dt;
      p.tilt += p.tiltSpeed * dt;

      if (p.y > height + 20) {
        p.y = -14 - Math.random() * 22;
        p.x = Math.random() * width;
      }
      if (p.x < -20) p.x = width + 18;
      else if (p.x > width + 20) p.x = -18;

      const color = palette[p.colorIdx];
      const flip = Math.cos(p.tilt);
      const scaleY = Math.abs(flip) * 0.85 + 0.15;
      const alpha = isDark ? p.alpha * 0.88 : p.alpha * 0.78;

      ctx.save();
      ctx.translate(p.x, p.y);
      ctx.rotate(p.rot);
      if (p.kind === 2) {
        ctx.fillStyle = color;
        ctx.globalAlpha = alpha * 0.82;
        ctx.beginPath();
        ctx.arc(0, 0, p.w, 0, Math.PI * 2);
        ctx.fill();
      } else if (p.kind === 3) {
        drawSparkle(p.w, color, alpha * (0.72 + 0.28 * Math.abs(flip)));
      } else {
        ctx.fillStyle = color;
        ctx.globalAlpha = alpha * (0.78 + 0.22 * Math.abs(flip));
        ctx.scale(1, scaleY);
        ctx.fillRect(-p.w * 0.5, -p.h * 0.5, p.w, p.h);
      }
      ctx.restore();
    }
    ctx.globalAlpha = 1;
    rafId = requestAnimationFrame(renderFrame);
  }

  function syncState() {
    document.documentElement.setAttribute("data-confetti", enabled ? "on" : "off");
    if (toggleBtn) {
      toggleBtn.setAttribute("aria-pressed", enabled ? "true" : "false");
      toggleBtn.setAttribute("title", enabled ? "Pause New Year's confetti" : "Enable New Year's confetti");
      toggleBtn.hidden = !!(forcedMq && forcedMq.matches);
    }
    if (enabled && !document.hidden && !(forcedMq && forcedMq.matches)) {
      lastTs = 0;
      if (!rafId) rafId = requestAnimationFrame(renderFrame);
    } else {
      if (rafId) {
        cancelAnimationFrame(rafId);
        rafId = 0;
      }
      ctx.clearRect(0, 0, width, height);
    }
  }

  if (toggleBtn) {
    toggleBtn.addEventListener("click", () => {
      enabled = !enabled;
      savedPref = enabled ? "on" : "off";
      try { localStorage.setItem(STORAGE_KEY, savedPref); } catch (_) {}
      syncState();
    });
  }

  window.addEventListener("resize", resize, { passive: true });
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) {
      if (rafId) { cancelAnimationFrame(rafId); rafId = 0; }
    } else if (enabled && !rafId) {
      lastTs = 0;
      rafId = requestAnimationFrame(renderFrame);
    }
  });

  if (window.matchMedia && window.matchMedia("(hover: hover) and (pointer: fine)").matches) {
    window.addEventListener("pointermove", (ev) => {
      if (!width) return;
      breezeTarget = ((ev.clientX / width) - 0.5) * 28;
    }, { passive: true });
  }

  if (motionMq && typeof motionMq.addEventListener === "function") {
    motionMq.addEventListener("change", (ev) => {
      if (savedPref === null) {
        enabled = !ev.matches;
        syncState();
      }
    });
  }

  if (forcedMq && typeof forcedMq.addEventListener === "function") {
    forcedMq.addEventListener("change", syncState);
  }

  resize();
  syncState();
})();
