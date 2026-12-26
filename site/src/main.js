import '@fontsource-variable/mona-sans/wdth.css';
import './style.css';
import { widgets, press as poke } from './live/views.js';
import { play } from './play.js';
const $ = (s, at = document) => at.querySelector(s), $$ = (s, at = document) => [...at.querySelectorAll(s)];
const still = matchMedia('(prefers-reduced-motion: reduce)').matches, stops = $$('.stop'), root = document.documentElement;

// The dark room. Without WebGL the page still works, with a picture of each widget beside its words.
let room = null; const buttons = $$('[data-slab]'), turns = buttons.map(() => 0);
async function start() {
  try { if (!document.createElement('canvas').getContext('webgl2')) throw 0; room = (await import('./scene.js')).build($('#stage'), still, ['playing', 'orbital-bare', 'weather', 'system', 'battery', 'pomodoro', 'count-flower', 'cookie']); } catch (e) { console.warn(e); root.classList.add('flat'); return; }
  const seen = () => scrollY < $('#rest').offsetTop, place = () => { room.go(scrollY / stops[0].offsetHeight); room.run(seen() && !document.hidden); root.classList.toggle('past', !seen()); }; room.jump(scrollY / stops[0].offsetHeight); place(); addEventListener('scroll', place, { passive: true }); document.addEventListener('visibilitychange', place);
  const ride = $('#ride'); let down = null;
  addEventListener('pointermove', (e) => { room.aim(e.clientX / innerWidth * 2 - 1, e.clientY / innerHeight * 2 - 1); if (down) room.pull((e.clientX - down.x) / innerWidth * 5); else if (e.pointerType === 'mouse' && ride.contains(e.target)) { const h = !e.target.closest('a,button') && room.hit(e); ride.style.cursor = h ? (h.button ? 'pointer' : 'grab') : ''; } }, { passive: true });
  // Drag a slab to turn it. Its own buttons work. Click anywhere else on it for the same thing the button beside it does.
  ride.addEventListener('pointerdown', (e) => { const h = !e.button && !e.target.closest('a,button,h1,h2,p') && room.hit(e); if (h) { down = { ...h, px: h.x, py: h.y, x: e.clientX, y: e.clientY }; if (e.pointerType === 'mouse') { e.preventDefault(); ride.style.cursor = 'grabbing'; } } });
  addEventListener('pointerup', (e) => { if (!down) return; const h = down; down = null; room.pull(0); ride.style.cursor = ''; if (Math.hypot(e.clientX - h.x, e.clientY - h.y) > 6) return; if (h.button || ['playing', 'cookie', 'pomodoro', 'stopwatch'].includes(h.name)) poke(h.name, h.px, h.py); else if (scrollY > stops[0].offsetHeight * 0.6) press(buttons.find((b) => +b.dataset.slab === h.k)); }); addEventListener('pointercancel', () => { down = null; room.pull(0); });
  root.classList.add('ready');
}
function press(b) { if (!b || !room) return; if (b.dataset.films === 'year') return room.year(); if (b.dataset.films === 'cookie') return poke('cookie', 82, 82); const k = buttons.indexOf(b), f = b.dataset.films.split(' '), says = b.dataset.says.split('|'); turns[k] = (turns[k] + 1) % f.length; room.swap(+b.dataset.slab, f[turns[k]]); b.textContent = says[turns[k] % says.length]; }
buttons.forEach((b) => b.addEventListener('click', () => press(b)));
start();

// Your own glass.
const glass = $('#glass'); $$('#tuner input[type=range]').forEach((r) => { const set = () => { glass.style.setProperty(`--${r.name}`, r.value); r.style.setProperty('--at', `${r.value}%`); }; r.addEventListener('input', set); set(); });
$$('#tuner input[type=radio]').forEach((r) => r.addEventListener('change', () => { glass.style.setProperty('--tint', r.value); }));
const flaps = $$('#glass .flap b'); function count() { const n = new Date(), left = Math.max(new Date(n.getFullYear() + 1, 0, 1) - n, 0) / 60000, v = [Math.floor(left / 1440), Math.floor(left / 60) % 24, Math.floor(left) % 60]; flaps.forEach((f, i) => { if (f.textContent !== String(v[i])) f.textContent = v[i]; }); } count(); setInterval(count, 5000);

play();
// The cookie's button says what comes next.
const oven = $('[data-films=cookie]'); setInterval(() => { const t = widgets.cookie.open_ ? 'Bake another' : 'Break the cookie'; if (oven.textContent !== t) oven.textContent = t; }, 200);
$$('.troupe button').forEach((b) => b.addEventListener('click', () => { b.classList.remove('hop'); void b.offsetWidth; b.classList.add('hop'); }));

const copy = $('#copy'); copy.addEventListener('click', async () => { const say = $('#copied'); try { await navigator.clipboard.writeText($('#commands').textContent.trim()); copy.textContent = 'Copied'; say.textContent = 'Copied. Paste it into Terminal.'; } catch { getSelection().selectAllChildren($('#commands')); say.textContent = 'Press Command-C to copy the selected lines.'; } setTimeout(() => { copy.textContent = 'Copy'; }, 2500); });

// Votes are reactions on a GitHub issue. This only reads how many there are.
const vote = $('#vote'); if (vote.dataset.issue) new IntersectionObserver(async ([e], o) => { if (!e.isIntersecting) return; o.disconnect(); try { const r = await fetch(`https://api.github.com/repos/ayuslharora/my-widgets/issues/${vote.dataset.issue}`); if (!r.ok) return; const { reactions } = await r.json(); $$('[data-vote]', vote).forEach((b) => { const n = reactions[b.dataset.vote] ?? 0; $('small', b).textContent = n === 1 ? '1 vote' : `${n} votes`; }); } catch { /* the links still work */ } }).observe(vote);
