// The collection. Each tile runs its widget: it draws it many times a second while you can see it, and passes on what you do to it.
import '@fontsource-variable/nunito';
import { widgets as W, draw, press } from './live/views.js';
import { motion } from './live/kit.js';
import { forecast, battery } from './live/data.js';
import { open } from './sheet.js';

const tiles = [], fast = 1000 / 58, calm = 1000 / 30; let last = 0, busy = 0;
function tile(f) {
  const el = f.querySelector('.tile'), c = el.querySelector('canvas'), me = W[f.dataset.w], t = { me, el, c, x: c.getContext('2d'), seen: false, buttons: new Map(), key: '' }; tiles.push(t);
  const spot = (e) => { const r = f.getBoundingClientRect(), k = me.w / r.width; return [(e.clientX - r.left) * k, (e.clientY - r.top) * k, r]; }, hover = matchMedia('(hover: hover)').matches && !motion.still; let down = null;
  el.addEventListener('pointerdown', (e) => { if (e.button) return; down = { x: e.clientX, moved: false }; t.dragged = false; });
  el.addEventListener('pointermove', (e) => {
    const [x, y, r] = spot(e); busy = performance.now(); if (hover) el.style.transform = `rotateY(${(x / me.w - 0.5) * 10}deg) rotateX(${(0.5 - y / 164) * 10}deg)`; me.at = [x, y]; if (!down) return; const d = e.clientX - down.x;
    if (!down.moved) { if (Math.abs(d) < 5) return; down.moved = t.dragged = true; down.x = e.clientX; el.setPointerCapture(e.pointerId); me.hold(); return; } me.move(d / r.width);
  });
  const up = (e) => { const was = down; down = null; busy = performance.now(); if (!was) return; if (was.moved) { me.let(); return; } if (e.type !== 'pointerup' || e.target.closest('button')) return; const [x, y] = spot(e); if (!press(me.name, x, y) && me.open) open(me.open); };
  el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up); el.addEventListener('pointerleave', () => { el.style.transform = ''; me.at = null; if (down && !down.moved) down = null; });
  // The same drag for the keyboard.
  if (me.range || me.pull) { c.tabIndex = 0; c.addEventListener('keydown', (e) => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (d) { me.hold(); me.move(d / 24); me.let(); } else if (e.key === 'Enter' || e.key === ' ') { if (!press(me.name, -1, -1) && me.open) open(me.open); } else return; e.preventDefault(); busy = performance.now(); }); }
  return t;
}
/// Real buttons over the drawn ones, so the keyboard and screen readers find them too.
function buttons(t) {
  const key = t.me.hits.map((h) => `${h.label}${Math.round(h.x)}`).join(); t.act = t.me.hits.map((h) => h.act); if (key === t.key) return; t.key = key; const had = document.activeElement?.parentElement === t.el ? [...t.el.querySelectorAll('button')].indexOf(document.activeElement) : -1; t.el.querySelectorAll('button').forEach((b) => b.remove());
  t.me.hits.forEach((h, i) => { const b = document.createElement('button'); b.type = 'button'; b.ariaLabel = h.label; if (h.w > 300) b.className = 'big'; Object.assign(b.style, { left: `${h.x / t.me.w * 100}%`, top: `${h.y / 1.64}%`, width: `${h.w / t.me.w * 100}%`, height: `${h.h / 1.64}%` }); b.addEventListener('click', () => { if (t.dragged) { t.dragged = false; return; } busy = performance.now(); t.act[i](); }); t.el.append(b); if (i === had) b.focus(); });
}
function paint(t) { const w = Math.round(t.el.clientWidth * Math.min(devicePixelRatio, 2.5)); if (!w) return; const h = Math.round(w * 164 / t.me.w); if (t.c.width !== w || t.c.height !== h) { t.c.width = w; t.c.height = h; } const k = w / t.me.w; t.x.setTransform(k, 0, 0, k, 0, 0); draw(t.me.name, t.x); buttons(t); }
/// Smooth while you use them, half as often when you only look, once a second for people who want no motion.
function loop(now) { requestAnimationFrame(loop); if (document.hidden) return; const lively = now - busy < 2500 || tiles.some((t) => t.seen && t.me.anim); if (now - last < (lively ? fast : motion.still ? 250 : calm) - 2) return; last = now; if (!motion.still) motion.t = now / 1000; for (const t of tiles) if (t.seen) paint(t); }

export function play() {
  document.querySelectorAll('[data-w]').forEach((f) => tile(f)); const eye = new IntersectionObserver((es) => { for (const e of es) { const t = tiles.find((o) => o.el === e.target); t.seen = e.isIntersecting; if (t.seen) paint(t); } }, { rootMargin: '80px' }); tiles.forEach((t) => eye.observe(t.el)); requestAnimationFrame(loop);
  document.querySelectorAll('[data-open]').forEach((b) => b.addEventListener('click', () => open(b.dataset.open))); const says = document.querySelector('[data-w=battery] span'), tell = () => { says.textContent = battery.real ? 'Your own battery, right now.' : 'Your browser hides yours, so drag this one. Click to plug it in.'; }; tell(); setInterval(tell, 1500); forecast(); setInterval(forecast, 20 * 6e4);
}
