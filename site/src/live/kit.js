// The few drawing tools the widgets share. Every widget draws in points, 344 or 164 wide and 164 tall, like on the Mac.
export const TAU = Math.PI * 2, clamp = (v, a = 0, b = 1) => Math.min(Math.max(v, a), b), mix = (a, b, k) => a + (b - a) * k;
export const mint = [120, 214, 179], orange = [255, 158, 66], alarm = [255, 115, 102], yellow = [255, 209, 77], clay = [245, 161, 125], violet = [179, 168, 255], white = [255, 255, 255], black = [0, 0, 0];
export const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`, soft = rgb(white, 0.75), gray = (w) => `rgb(${w * 255},${w * 255},${w * 255})`, hex = (h) => [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16));
export const level = (n, good, fair) => (n < good ? mint : n < fair ? orange : alarm), bright = (c) => (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255;
// Apple's rounded face is only there in Safari. The one we bring is lighter, so it gets more weight.
const apple = (() => { const x = document.createElement('canvas').getContext('2d'), w = (f) => { x.font = `80px ${f}`; return x.measureText('Rag 0123').width; }; return w('ui-rounded, monospace') !== w('monospace'); })();
export const fig = (s, w = 500) => `${apple ? w : Math.min(w + 170, 900)} ${s}px ui-rounded, "SF Pro Rounded", "Nunito Variable", system-ui`, sys = (s, w = 400) => `${w} ${s}px -apple-system, BlinkMacSystemFont, "Mona Sans Variable", system-ui, sans-serif`, slim = (s) => `700 condensed ${s}px "Mona Sans Variable", system-ui`;
export const span = (m) => (m >= 60 ? `${Math.floor(m / 60)}h ${Math.floor(m) % 60}m` : `${Math.floor(m)}m`), far = (m) => (m > 2880 ? `${Math.floor(m / 1440)} days` : span(m));
export const hm = (d) => d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }), midnight = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate()), daysTo = (a, b) => Math.round((midnight(b) - midnight(a)) / 864e5);
export const clock = (s) => { const n = Math.max(Math.floor(s + 1e-6), 0), p = (v) => String(v).padStart(2, '0'); return n >= 3600 ? `${Math.floor(n / 3600)}:${p(Math.floor(n / 60) % 60)}:${p(n % 60)}` : `${Math.floor(n / 60)}:${p(n % 60)}`; };

/// Seconds of movement. It stands still for people who asked for less motion.
export const motion = { t: 0, still: matchMedia('(prefers-reduced-motion: reduce)').matches };
export const turn = (period, back) => (back ? -1 : 1) * (motion.t / period) * TAU;

export function linear(x, x0, y0, x1, y1, ...stops) { const g = x.createLinearGradient(x0, y0, x1, y1); stops.forEach((s, i) => (Array.isArray(s) ? g.addColorStop(s[0], s[1]) : g.addColorStop(i / (stops.length - 1), s))); return g; }
export function radial(x, cx, cy, r0, r1, ...stops) { const g = x.createRadialGradient(cx, cy, r0, cx, cy, r1); stops.forEach((s, i) => (Array.isArray(s) ? g.addColorStop(s[0], s[1]) : g.addColorStop(i / (stops.length - 1), s))); return g; }
export const lit = (x, y, h, c, low = 0.62) => linear(x, 0, y, 0, y + h, rgb(c), rgb(c, low));
export function box(x, X, Y, W, H, r, fill) { x.beginPath(); x.roundRect(X, Y, Math.max(W, 0), Math.max(H, 0), r); if (fill) { x.fillStyle = fill; x.fill(); } }
export function dot(x, cx, cy, r, fill) { x.beginPath(); x.arc(cx, cy, Math.max(r, 0), 0, TAU); if (fill) { x.fillStyle = fill; x.fill(); } }
export function ring(x, cx, cy, r, w, style) { dot(x, cx, cy, r); x.lineWidth = w; x.strokeStyle = style; x.stroke(); }
/// A ring that fades from nothing to its colour as it goes round.
export function comet(x, cx, cy, r, w, c, angle, most = 1) { const g = x.createConicGradient(angle, cx, cy); g.addColorStop(0, rgb(c, 0)); g.addColorStop(1, rgb(c, most)); ring(x, cx, cy, r, w, g); }
export function within(x, path, draw) { x.save(); path(); x.clip(); draw(); x.restore(); }
export function glow(x, colour, blur, dy, draw) { x.save(); const k = x.getTransform().a; x.shadowColor = colour; x.shadowBlur = blur * 2 * k; x.shadowOffsetY = dy * k; draw(); x.restore(); }

/// Words. `max` cuts them short with an ellipsis, `squeeze` makes them smaller instead.
export function say(x, s, X, Y, font, fill = '#fff', { at = 'left', max = 0, squeeze = false, track = 0 } = {}) {
  s = String(s); x.font = font; x.textAlign = at; x.fillStyle = fill; if ('letterSpacing' in x) x.letterSpacing = `${track}px`; let w = x.measureText(s).width;
  if (max && w > max) { if (squeeze) { const k = Math.max(max / w, 0.6); x.save(); x.translate(X, Y); x.scale(k, k); x.fillText(s, 0, 0); x.restore(); return w * k; } while (s.length > 1 && x.measureText(`${s}…`).width > max) s = s.slice(0, -1); s = `${s.trimEnd()}…`; w = x.measureText(s).width; }
  x.fillText(s, X, Y); return w;
}
/// Figures that don't jump about: every digit gets the same room.
export function digits(x, s, X, Y, font, fill = '#fff', at = 'left') {
  x.font = font; x.fillStyle = fill; x.textAlign = 'center'; if ('letterSpacing' in x) x.letterSpacing = '0px'; const d = Math.max(...'0123456789'.split('').map((c) => x.measureText(c).width)), wide = (c) => (/\d/.test(c) ? d : x.measureText(c).width), all = [...s].reduce((n, c) => n + wide(c), 0); let p = at === 'right' ? X - all : at === 'center' ? X - all / 2 : X;
  for (const c of s) { const w = wide(c); x.fillText(c, p + w / 2, Y); p += w; } return all;
}
/// The top edge of a huge wheel with a wavy rim, turning: it looks like flowing water.
export function water(x, X, W, top, bottom, { waves, high, wheel, period, back }, fill) {
  const R = wheel / 2 - high, cy = top + wheel / 2, mid = X + W / 2, a0 = turn(period, back); x.beginPath(); x.moveTo(X, Math.max(bottom, top));
  for (let p = X; p <= X + W + 0.01; p += 1.5) { const a = Math.asin(clamp((p - mid) / R, -1, 1)), d = R + Math.sin((a - a0) * waves) * high; x.lineTo(p, cy - d * Math.cos(a)); } x.lineTo(X + W + 1, Math.max(bottom, top)); x.closePath(); x.fillStyle = fill; x.fill();
}
/// Light that sweeps over whatever is clipped.
export function sheen(x, X, Y, W, H, period) { const d = Math.max(W * 1.6, 60), cx = X + W / 2, cy = Y + H / 2 + d * 0.3, g = x.createConicGradient(turn(period), cx, cy); g.addColorStop(0, rgb(white, 0)); g.addColorStop(0.06, rgb(white, 0.75)); g.addColorStop(0.12, rgb(white, 0)); g.addColorStop(1, rgb(white, 0)); x.fillStyle = g; x.fillRect(X, Y, W, H); }

const kept = new Map(), keep = (k, make) => { if (!kept.has(k)) kept.set(k, make()); return kept.get(k); };
/// Stars, rain or snow, scattered over a ring that turns. The same dice as in the app, so the same sky.
export function specks(x, cx, cy, angle, count, inner, outer, seed, tall, wide, fill) {
  const p = keep(`s${[count, inner, outer, seed, tall, wide]}`, () => { let n = BigInt(seed); const r = () => { n = (n * 6364136223846793005n + 1442695040888963407n) & 0xffffffffffffffffn; return Number(n >> 33n) / 2 ** 31; }, all = new Path2D(); for (let i = 0; i < count; i++) { const d = Math.sqrt(inner * inner + r() * (outer * outer - inner * inner)), a = r() * TAU, k = 0.5 + r() * 0.7, one = new Path2D(); one.roundRect(d - wide * k / 2, -tall * k / 2, wide * k, tall * k, Math.min(wide, tall) * k / 2); all.addPath(one, new DOMMatrix().translate(cx * 0, 0).rotate(a * 360 / TAU)); } return all; });
  x.save(); x.translate(cx, cy); x.rotate(angle); x.fillStyle = fill; x.fill(p); x.restore();
}
/// Something costly, drawn once and then only copied.
export const once = (key, w, h, draw) => keep(`o${key}`, () => { const c = document.createElement('canvas'); c.width = w * 3; c.height = h * 3; const x = c.getContext('2d'); x.scale(3, 3); draw(x); return c; });
/// A separate sheet for things that are cut out of each other.
const sheets = {}; export function sheet(x, key, w, h, draw) { const k = Math.min(x.getTransform().a, 4), c = sheets[key] ??= document.createElement('canvas'), W = Math.ceil(w * k), H = Math.ceil(h * k); if (c.width !== W || c.height !== H) { c.width = W; c.height = H; } const s = c.getContext('2d'); s.setTransform(1, 0, 0, 1, 0, 0); s.globalCompositeOperation = 'source-over'; s.clearRect(0, 0, W, H); s.setTransform(k, 0, 0, k, 0, 0); draw(s); return c; }
export const image = (src) => keep(`i${src}`, () => { const i = new Image(); i.decoding = 'async'; i.src = src; return i; });
export function put(x, i, X, Y, W, H, ...from) { if (i.complete === false || i.naturalWidth === 0) return; if (from.length) x.drawImage(i, ...from, X, Y, W, H); else x.drawImage(i, X, Y, W, H); }
export function about(x, cx, cy, angle, draw) { x.save(); x.translate(cx, cy); x.rotate(angle); draw(); x.restore(); }

/// The dark glass they all sit on.
export function glass(x, w) { x.fillStyle = '#212123'; x.fillRect(0, 0, w, 164); x.fillStyle = radial(x, 0, 0, 0, 260, rgb(white, 0.09), rgb(white, 0)); x.fillRect(0, 0, w, 164); }
export function empty(x, title, line) { say(x, title, 16, 31, sys(15, 600)); say(x, line, 16, 50, sys(12), soft); }

/// Small signs, about 12 points wide around the middle.
export const signs = {
  play: (x, s) => { x.beginPath(); x.moveTo(-s * 0.36, -s * 0.46); x.lineTo(s * 0.5, 0); x.lineTo(-s * 0.36, s * 0.46); x.closePath(); x.lineJoin = 'round'; x.lineWidth = s * 0.14; x.fill(); x.stroke(); },
  pause: (x, s) => { box(x, -s * 0.42, -s * 0.5, s * 0.3, s, s * 0.08, x.fillStyle); box(x, s * 0.12, -s * 0.5, s * 0.3, s, s * 0.08, x.fillStyle); },
  next: (x, s) => { for (const d of [-0.62, 0.02]) { x.beginPath(); x.moveTo(s * d, -s * 0.38); x.lineTo(s * (d + 0.6), 0); x.lineTo(s * d, s * 0.38); x.closePath(); x.lineJoin = 'round'; x.lineWidth = s * 0.1; x.fill(); x.stroke(); } },
  previous: (x, s) => { x.scale(-1, 1); signs.next(x, s); },
  skip: (x, s, back) => { x.save(); if (back) x.scale(-1, 1); x.lineWidth = s * 0.1; x.beginPath(); x.arc(0, s * 0.04, s * 0.46, -1.1, TAU - 1.75); x.stroke(); x.beginPath(); x.moveTo(-s * 0.1, -s * 0.66); x.lineTo(s * 0.26, -s * 0.42); x.lineTo(-s * 0.1, -s * 0.18); x.closePath(); x.fill(); x.restore(); say(x, '15', 0, s * 0.2, sys(s * 0.42, 700), x.fillStyle, { at: 'center' }); },
  speaker: (x, s, more) => { x.beginPath(); x.moveTo(-s * 0.7, -s * 0.18); x.lineTo(-s * 0.45, -s * 0.18); x.lineTo(-s * 0.1, -s * 0.48); x.lineTo(-s * 0.1, s * 0.48); x.lineTo(-s * 0.45, s * 0.18); x.lineTo(-s * 0.7, s * 0.18); x.closePath(); x.fill(); x.fillRect(s * 0.14, -s * 0.07, s * 0.52, s * 0.14); if (more) x.fillRect(s * 0.33, -s * 0.26, s * 0.14, s * 0.52); },
  bolt: (x, s) => { x.beginPath(); x.moveTo(s * 0.12, -s * 0.55); x.lineTo(-s * 0.34, s * 0.1); x.lineTo(-s * 0.03, s * 0.1); x.lineTo(-s * 0.12, s * 0.55); x.lineTo(s * 0.34, -s * 0.12); x.lineTo(s * 0.03, -s * 0.12); x.closePath(); x.fill(); },
  spark: (x, s) => { const star = (cx, cy, r) => { x.beginPath(); for (let i = 0; i < 4; i++) { const a = i * TAU / 4 - TAU / 4; x[i ? 'quadraticCurveTo' : 'moveTo'](...(i ? [cx, cy] : []), cx + Math.cos(a) * r, cy + Math.sin(a) * r); } x.quadraticCurveTo(cx, cy, cx, cy - r); x.fill(); }; star(s * 0.12, s * 0.06, s * 0.5); star(-s * 0.34, -s * 0.34, s * 0.24); },
  heart: (x, s) => { x.beginPath(); x.moveTo(0, s * 0.45); x.bezierCurveTo(-s * 0.95, -s * 0.15, -s * 0.4, -s * 0.8, 0, -s * 0.25); x.bezierCurveTo(s * 0.4, -s * 0.8, s * 0.95, -s * 0.15, 0, s * 0.45); x.fill(); },
  sun: (x, s) => { dot(x, 0, 0, s * 0.25, x.fillStyle); x.lineWidth = s * 0.11; x.lineCap = 'round'; for (let i = 0; i < 8; i++) { const a = i * TAU / 8; x.beginPath(); x.moveTo(Math.cos(a) * s * 0.4, Math.sin(a) * s * 0.4); x.lineTo(Math.cos(a) * s * 0.54, Math.sin(a) * s * 0.54); x.stroke(); } },
  flag: (x, s) => { x.fillRect(-s * 0.42, -s * 0.5, s * 0.1, s); x.beginPath(); x.moveTo(-s * 0.3, -s * 0.46); x.lineTo(s * 0.5, -s * 0.46); x.lineTo(s * 0.28, -s * 0.18); x.lineTo(s * 0.5, s * 0.1); x.lineTo(-s * 0.3, s * 0.1); x.fill(); },
  back: (x, s) => { x.lineWidth = s * 0.2; x.lineCap = x.lineJoin = 'round'; x.beginPath(); x.moveTo(s * 0.2, -s * 0.42); x.lineTo(-s * 0.24, 0); x.lineTo(s * 0.2, s * 0.42); x.stroke(); },
};
export function sign(x, name, cx, cy, s, fill = '#fff', extra) { x.save(); x.translate(cx, cy); x.fillStyle = x.strokeStyle = fill; signs[name](x, s, extra); x.restore(); }
/// How far a spring has come after t seconds.
export function spring(t, length, bounce) { if (t <= 0) return 0; const w = TAU / length, z = 1 - bounce, d = w * Math.sqrt(Math.max(1 - z * z, 1e-4)); return 1 - Math.exp(-z * w * t) * (Math.cos(d * t) + z * w / d * Math.sin(d * t)); }
