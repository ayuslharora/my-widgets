// The playable collection. Each widget has strips drawn by its own code: 48 steps of what you can drag, and other strips for what a click changes.
const N = 48, COLS = 6, clamp = (v) => Math.min(Math.max(v, 0), 1), phase = 30 / 115, wait = (ms) => new Promise((r) => setTimeout(r, ms));
const chips = (more) => [['Pause or continue', 149, 134, 54, 28, (t) => { t.off = !t.off; if (t.off) t.keep = true; else run(t); }], ...more];
const media = [['Back to the start', 165, 131, 34, 34, (t) => { t.k = 0; run(t); }], ['Back 15 seconds', 204, 131, 32, 34, (t) => { t.k = clamp(t.k - 15 / 214); }], ['Play or pause', 241, 131, 38, 38, (t) => { t.off = !t.off; if (!t.off) run(t); }], ['Forward 15 seconds', 278, 131, 32, 34, (t) => { t.k = clamp(t.k + 15 / 214); }], ['Next song', 316, 131, 34, 34, (t) => { t.alt = !t.alt; t.k = 0; run(t); }]];
// from: where the moving picture stands. speed: how much of the strip passes in a second while it runs.
const what = {
  playing: { from: 0.37, speed: 1 / 214, strip: (t) => `playing${t.alt ? '-b' : ''}${t.off ? '-off' : ''}`, buttons: media },
  orbital: {}, battery: { from: 0.61, strip: (t) => (t.alt ? 'battery-on' : 'battery'), tap: (t) => { t.alt = !t.alt; if (t.alt) glide(t, 1, 5200 * (1 - t.k) + 300); else show(t); } },
  weather: { from: 0.47, strip: (t) => ['weather', 'weather-rain', 'weather-snow'][t.turn % 3], tap: (t) => { t.turn++; show(t); } },
  clock: { from: 0.42 }, month: { from: 0.83 }, storage: { from: 0.63 }, next: { from: 0.82 }, today: { from: 0.51 }, 'claude-today': { from: 0.35 }, 'codex-today': { from: 0.3 }, 'claude-code': { from: 0.9 }, 'screen-time': { from: 0.5 },
  system: { from: 0.32, strip: (t) => (t.top ? 'system-top' : 'system'), frame: (t) => (t.top ? t.top - 1 : null), tap: (t) => { if (t.top) { t.top = 0; show(t); } else sweep(t); }, buttons: [['Processor', 162, 74, 44, 120, 1], ['Graphics', 211, 74, 44, 120, 2], ['Memory', 260, 74, 44, 120, 3]].map(([n, x, y, w, h, k]) => [n, x, y, w, h, (t) => { t.top = t.top ? 0 : k; }]) },
  pomodoro: { from: 0.078, speed: 1 / 6900, strip: (t) => (t.off ? 'pomodoro-off' : 'pomodoro'), buttons: chips([['Skip', 208, 134, 42, 28, (t) => { const at = t.k / phase, p = Math.floor(at + 1e-6), rest = 25 / 30; t.k = clamp((at - p < rest - 1e-6 ? p + rest : p + 1) * phase + 0.004); if (t.k >= 0.99) t.k = 0; }], ['Reset', 270, 134, 46, 28, (t) => { t.k = 0; t.off = true; }]]) },
  timer: { from: 0.367, speed: 1 / 900, strip: (t) => (t.off ? 'timer-off' : 'timer'), tap: (t) => { if (t.k >= 0.99) { t.k = 0; t.off = false; show(t); } else sweep(t); }, buttons: chips([['Cancel', 216, 134, 50, 28, (t) => { t.k = t.k >= 0.99 ? 0 : 1; t.off = false; }]]) },
  stopwatch: { from: 0.42, speed: 1 / 1800, strip: (t) => (t.off ? 'stopwatch-off' : 'stopwatch'), buttons: chips([['Reset', 215, 134, 46, 28, (t) => { t.k = 0; t.off = true; }]]) },
  cookie: { stay: true, strip: (t) => ['cookie', 'cookie-b', 'cookie-c'][t.turn % 3], tap: (t) => { if (t.k > 0.5) { t.turn++; t.k = 0; show(t); } else glide(t, 1, 3400); } },
  'count-flower': { from: 0.74 }, 'count-tide': { from: 0.8 }, 'count-beads': { from: 0.52 }, 'count-moon': { from: 0.82 }, 'count-flip': { from: 0.89 }, 'count-number': {},
};

// Strips are big, so only the last few stay in memory.
const kept = new Map(); function strip(name) { let s = kept.get(name); if (s) { kept.delete(name); kept.set(name, s); return s; } const i = new Image(); i.src = `/play/${name}.webp`; s = { i, ready: false }; s.load = i.decode().then(() => { s.ready = true; }).catch(() => { kept.delete(name); }); kept.set(name, s); if (kept.size > 9) kept.delete(kept.keys().next().value); return s; }
// Fetched ahead, but only unpacked when you touch the widget.
const asked = new Set(); function fetchAhead(names) { if (navigator.connection?.saveData) return; for (const n of names) if (!asked.has(n)) { asked.add(n); fetch(`/play/${n}.webp`, { priority: 'low' }).then((r) => r.blob()).catch(() => asked.delete(n)); } }
const others = { playing: ['playing-off', 'playing-b', 'playing-b-off'], battery: ['battery-on'], weather: ['weather-rain', 'weather-snow'], system: ['system-top'], pomodoro: ['pomodoro-off'], timer: ['timer-off'], stopwatch: ['stopwatch-off'], cookie: ['cookie-b', 'cookie-c'] };
const nameOf = (t) => t.w.strip?.(t) ?? t.name;
async function show(t) {
  const name = nameOf(t), s = strip(name), mine = t.ask = (t.ask ?? 0) + 1; t.used = performance.now(); if (!s.ready) { await s.load; if (!s.ready || mine !== t.ask) return; }
  const set = t.w.frame?.(t), n = name === 'system-top' ? 3 : N, f = set ?? Math.round(clamp(t.k) * (n - 1)), cols = Math.min(COLS, n), w = s.i.width / cols, h = s.i.height / Math.ceil(n / COLS); if (t.c.width !== w) { t.c.width = w; t.c.height = h; } const x = t.c.getContext('2d'); x.clearRect(0, 0, w, h); x.drawImage(s.i, (f % COLS) * w, Math.floor(f / COLS) * h, w, h, 0, 0, w, h); t.el.classList.add('held'); t.range.value = Math.round(t.k * (N - 1)); home(t);
}
/// After a while it goes back to its own moving picture, unless you paused it or broke it.
function home(t) { clearTimeout(t.later); if (t.w.stay || t.off || t.alt || t.top || t.turn) return; t.later = setTimeout(() => { if (t.down || t.anim) return home(t); t.el.classList.remove('held'); t.k = t.w.from ?? 0; }, 5000); }
function glide(t, to, ms, then) { cancelAnimationFrame(t.anim); const from = t.k, start = performance.now(); if (still) { t.k = to; t.anim = 0; show(t); then?.(); return; } const step = (now) => { const q = Math.min((now - start) / ms, 1); t.k = from + (to - from) * (t.w.stay ? q : q < 0.5 ? 2 * q * q : 1 - (2 - 2 * q) ** 2 / 2); show(t); if (q < 1) t.anim = requestAnimationFrame(step); else { t.anim = 0; then?.(); } }; t.anim = requestAnimationFrame(step); }
/// A click on the glass itself runs through everything the widget can show, and comes back.
async function sweep(t) { const back = t.w.from ?? 0; await strip(nameOf(t)).load; glide(t, 1, 2600 * (1 - t.k) + 500, () => setTimeout(() => { if (!t.down && !t.anim) glide(t, back, 1100); }, 700)); }
/// Songs and timers go on by themselves.
function run(t) { clearInterval(t.tick); t.keep = true; t.tick = setInterval(() => { if (t.off || t.down || t.anim || !t.el.classList.contains('held')) return; t.k = clamp(t.k + t.w.speed); show(t); }, 1000); }

let still = false;
export function play(calm) {
  still = calm; const hover = matchMedia('(hover: hover)').matches && !still, all = {};
  const near = new IntersectionObserver((es) => { for (const e of es) if (e.isIntersecting) { near.unobserve(e.target); const n = e.target.dataset.w; fetchAhead([n]); setTimeout(() => fetchAhead(others[n] ?? []), 1200); } }, { rootMargin: '500px 0px' });
  document.querySelectorAll('[data-w]').forEach((f) => {
    near.observe(f); const el = f.querySelector('.tile'), name = f.dataset.w, w = what[name], t = all[name] = { name, w, el, c: el.querySelector('canvas'), range: el.querySelector('input'), k: w.from ?? 0, turn: 0 }, wide = f.classList.contains('wide') ? 344 : 164; t.range.value = t.k * (N - 1);
    for (const [label, x, y, bw, bh, act] of w.buttons ?? []) { const b = document.createElement('button'); b.type = 'button'; b.ariaLabel = label; Object.assign(b.style, { left: `${x / wide * 100}%`, top: `${y / 164 * 100}%`, width: `${bw / wide * 100}%`, height: `${bh / 164 * 100}%` }); b.addEventListener('click', () => { if (t.dragged) { t.dragged = false; return; } cancelAnimationFrame(t.anim); t.anim = 0; act(t); show(t); }); el.append(b); }
    const tap = () => (w.tap ?? sweep)(t); el.addEventListener('pointerenter', () => strip(nameOf(t)));
    el.addEventListener('pointerdown', (e) => { if (e.button) return; strip(nameOf(t)); t.down = { x: e.clientX, k: t.k, moved: false, on: e.target.closest('button') }; t.dragged = false; });
    el.addEventListener('pointermove', (e) => {
      const r = f.getBoundingClientRect(); if (hover) el.style.transform = `rotateY(${((e.clientX - r.left) / r.width - 0.5) * 12}deg) rotateX(${(0.5 - (e.clientY - r.top) / r.height) * 12}deg)`; if (!t.down) return; const d = e.clientX - t.down.x; if (!t.down.moved) { if (Math.abs(d) < 5) return; t.down.moved = t.dragged = true; el.setPointerCapture(e.pointerId); cancelAnimationFrame(t.anim); t.anim = 0; t.top = 0; t.down.x = e.clientX; return; }
      t.k = clamp(t.down.k + d / r.width * 1.15); show(t); });
    const up = (e) => { const d = t.down; t.down = null; if (d?.on && !d.moved) return; if (d && !d.moved && e.type === 'pointerup') tap(); else if (d) home(t); }; el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up); el.addEventListener('pointerleave', () => { el.style.transform = ''; if (t.down && !t.down.moved) t.down = null; });
    t.range.addEventListener('input', () => { t.k = t.range.value / (N - 1); show(t); }); t.range.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); tap(); } });
  });
  // A few move by themselves the first time you see them, so you know that you can.
  if (!still) new IntersectionObserver(async ([e], o) => { if (!e.isIntersecting) return; o.disconnect(); for (const n of ['battery', 'orbital', 'clock']) { if (!all[n].down && !all[n].el.classList.contains('held')) sweep(all[n]); await wait(350); } }, { threshold: 0.4 }).observe(document.querySelector('.grid .tile'));
}
