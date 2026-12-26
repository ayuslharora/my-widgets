// What the widgets know. Everything is worked out here or kept in this browser. Only the weather is looked up.
import { clamp, midnight, daysTo } from './kit.js';
import { chime } from './music.js';
const read = (k, d) => { try { return JSON.parse(localStorage.getItem(`mw-${k}`)) ?? d; } catch { return d; } }, write = (k, v) => { try { localStorage.setItem(`mw-${k}`, JSON.stringify(v)); } catch { /* it still works until you leave */ } };

// Timers, counted exactly like in the app: when it started, and what it had before that.
const fresh = () => ({ start: null, kept: 0, length: 0 });
export const timers = read('timers', { pomodoro: fresh(), timer: fresh(), stopwatch: fresh() });
export const spent = (r) => r.kept + (r.start ? Math.max(Date.now() - r.start, 0) / 1000 : 0), begun = (r) => !!r.start || r.kept > 0;
export const phases = (() => { let at = 0; const out = []; for (let round = 1; round <= 4; round++) for (const rest of [false, true]) { const long = (rest ? (round === 4 ? 15 : 5) : 25) * 60; out.push({ round, rest, from: at, to: at + long }); at += long; } return out; })();
export const phase = () => { const e = spent(timers.pomodoro); return phases.find((p) => e < p.to) ?? null; };
const named = () => { const p = phase(); return p ? phases.indexOf(p) : 99; }; let was = named(), over = spent(timers.timer) >= timers.timer.length;
export function tell(which, word) {
  const r = timers[which]; if (which === 'pomodoro' && word === 'start' && !phase()) Object.assign(r, fresh());
  if (typeof word === 'number') Object.assign(r, { start: Date.now(), kept: 0, length: word }); else if (word === 'start') r.start ??= Date.now(); else if (word === 'pause') { r.kept = spent(r); r.start = null; } else if (word === 'reset') Object.assign(r, fresh()); else if (word === 'skip') { const p = phase(); if (p) { r.kept = p.to; if (r.start) r.start = Date.now(); } } settle();
}
/// Winding one forward or back by hand.
export function wind(which, seconds) { const r = timers[which]; r.kept = Math.max(seconds, 0); if (r.start) r.start = Date.now(); settle(); }
function settle() { was = named(); over = spent(timers.timer) >= timers.timer.length; write('timers', timers); }
setInterval(() => { const n = named(), o = spent(timers.timer) >= timers.timer.length; if ((n !== was && timers.pomodoro.start) || (o && !over && timers.timer.start)) chime(); was = n; over = o; }, 400);

// Your events. Until you add your own, a few made-up ones that always fit today.
const at = (d, h) => { const t = midnight(new Date()); t.setDate(t.getDate() + d); t.setMinutes(h * 60); return +t; }, colours = [[255, 158, 66], [120, 214, 179], [179, 168, 255], [255, 209, 77], [245, 161, 125]];
const samples = () => [['Stand-up', 0, 10, 0.5], ['Lunch with Sam', 0, 13, 1], ['Design review', 0, 18, 1], ['Dinner', 0, 21, 1], ['Send the report', 1, 10, 1], ['Train home', 2, 9.5, 2], ['Movie night', 3, 19, 2]].map(([name, d, h, l]) => ({ name, start: at(d, h), end: at(d, h) + l * 36e5 }));
let mine = read('events', null); export const own = () => !!mine;
export const events = () => (mine ?? samples()).map((e, i) => ({ ...e, colour: colours[i % 5] })).sort((a, b) => a.start - b.start);
export function addEvent(e) { mine = [...(mine ?? []), e]; write('events', mine); } export function dropEvent(e) { mine = (mine ?? []).filter((o) => o.name !== e.name || o.start !== e.start); if (!mine.length) mine = null; write('events', mine); }

// Countdowns: real days that come round by themselves, until you set your own.
const next = (m, d) => { const n = new Date(), t = new Date(n.getFullYear(), m - 1, d); return t < midnight(n) ? new Date(n.getFullYear() + 1, m - 1, d) : t; };
const fullMoon = () => { const lunar = 29.530588853, age = (((Date.now() / 864e5 + 2440587.5 - 2451550.1) / lunar) % 1) * lunar, left = (lunar * 1.5 - age) % lunar; return new Date(Date.now() + left * 864e5); }, month = () => { const n = new Date(); return new Date(n.getFullYear(), n.getMonth() + 1, 1); };
const days = { 'count-flip': () => ({ name: 'New Year', date: next(1, 1), icon: 'spark' }), 'count-flower': () => ({ name: "Valentine's Day", date: next(2, 14) }), 'count-tide': () => ({ name: 'Midsummer', date: next(6, 21), total: 365, icon: 'sun', tint: '2F7F7A' }), 'count-beads': () => { const d = month(), n = new Date(); return { name: `Hello ${d.toLocaleDateString([], { month: 'long' })}`, date: d, total: daysTo(new Date(n.getFullYear(), n.getMonth(), 1), d), icon: 'flag', tint: 'E8BC4E' }; }, 'count-moon': () => ({ name: 'Full moon', date: fullMoon(), total: 29, icon: 'spark', tint: '6E4668' }), 'count-number': () => ({ name: 'Spring', date: next(3, 20), icon: 'heart', tint: '3E5F96' }) };
const set = read('days', {}); export const paints = { Ink: '23252B', Brick: 'A8472F', Honey: 'E8BC4E', Moss: '5B7A4A', Lagoon: '2F7F7A', Denim: '3E5F96', Plum: '6E4668', Rose: 'D98A92', Linen: 'E9E1D3' };
export function countdown(which) { const d = days[which](), m = set[which]; if (!m) return d; const [y, mo, da] = m.date.split('-').map(Number), date = new Date(y, mo - 1, da); return { name: m.name, date, tint: m.tint || null, icon: d.icon, total: Math.max(daysTo(new Date(m.from), date), 1), own: true }; }
export function setCountdown(which, v) { if (v) set[which] = { ...v, from: Date.now() }; else delete set[which]; write('days', set); }

// The battery. Chrome, Edge and Brave tell a page how full it is. Safari and Firefox don't.
export const battery = { real: false, level: 62, charging: false, minutes: 290 };
navigator.getBattery?.().then((b) => { const look = () => { battery.real = true; battery.level = Math.round(b.level * 100); battery.charging = b.charging; const s = b.charging ? b.chargingTime : b.dischargingTime; battery.minutes = Number.isFinite(s) && s > 0 ? s / 60 : null; battery.told?.(); }; look(); for (const e of ['levelchange', 'chargingchange', 'chargingtimechange', 'dischargingtimechange']) b.addEventListener(e, look); }).catch(() => {});

// The weather, from Open-Meteo, for the city your clock is set to or the one you choose.
export const weather = { ready: false, place: 'New Delhi', zone: 'Asia/Kolkata', temps: [24, 23, 21, 20, 19, 18, 17, 16, 15, 15, 14, 14, 15, 16, 18, 20, 22, 24, 25, 25, 24, 23, 21, 20, 19, 18, 17, 16, 15, 15], codes: Array(30).fill(2), times: null, sunrise: 432, sunset: 1052, cold: 20 };
let city = read('city', null); const f = Intl.DateTimeFormat().resolvedOptions(), warm = new Set(['US', 'LR', 'BS', 'BZ', 'KY', 'PW']);
export async function search(name) { const r = await fetch(`https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(name)}&count=5`); if (!r.ok) throw r.status; return ((await r.json()).results ?? []).map((c) => ({ name: c.name, region: [c.admin1, c.country].filter(Boolean).join(', '), lat: c.latitude, lon: c.longitude, f: warm.has(c.country_code) })); }
export async function setCity(c) { city = c; write('city', c); await forecast(); }
export async function forecast() {
  try {
    if (!city) { const n = /Kolkata|Calcutta/.test(f.timeZone) ? 'New Delhi' : f.timeZone.split('/').pop().replaceAll('_', ' '); if (/^(UTC|GMT|Etc)/.test(f.timeZone) || !n) return; city = (await search(n))[0]; if (!city) return; }
    const r = await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${city.lat}&longitude=${city.lon}&current=temperature_2m,weather_code&hourly=temperature_2m,weather_code&daily=sunrise,sunset&forecast_hours=30&forecast_days=1&timezone=auto${city.f ? '&temperature_unit=fahrenheit' : ''}`); if (!r.ok) return;
    const j = await r.json(), mins = (t) => t.slice(11, 13) * 60 + +t.slice(14, 16); Object.assign(weather, { ready: true, place: city.name, zone: j.timezone, cold: city.f ? 68 : 20, temps: j.hourly.temperature_2m, codes: j.hourly.weather_code, times: j.hourly.time.map((t) => +t.slice(11, 13)), now: j.current.temperature_2m, code: j.current.weather_code, sunrise: mins(j.daily.sunrise[0]), sunset: mins(j.daily.sunset[0]) });
  } catch { /* the sample stays */ }
}
export const minuteThere = (d) => { const [h, m] = d.toLocaleTimeString('en-GB', { timeZone: weather.zone, hour: '2-digit', minute: '2-digit' }).split(':').map(Number); return (h % 24) * 60 + m; };

// Where you spend your time on this page. It is forgotten when you leave.
export const stay = { began: Date.now(), total: 0, parts: {}, towers: Array(24).fill(0), minute: 0 };
const parts = [['ride', 'The tour'], ['wall', 'Widgets'], ['company', 'Mascots'], ['tuner', 'Your glass'], ['install', 'Install'], ['vote', 'Votes']];
setInterval(() => { const m = Math.floor((Date.now() - stay.began) / 6e4); while (stay.minute < m) { stay.minute++; stay.towers.shift(); stay.towers.push(0); } if (document.hidden) return; stay.total++; stay.towers[23]++; const mid = innerHeight / 2, here = parts.find(([id]) => { const r = document.getElementById(id)?.getBoundingClientRect(); return r && r.top <= mid && r.bottom > mid; }); if (here) stay.parts[here[1]] = (stay.parts[here[1]] ?? 0) + 1; }, 1000);

/// The made-up Mac behind System and Storage. A page can't look inside a real one.
export const mac = { load: 0.32, free: 182, wobble(i) { const t = performance.now() / 1000; return Math.sin(t * 0.31 + i * 2.1) * 0.5 + Math.sin(t * 0.83 + i * 4.7) * 0.32 + Math.sin(t * 1.9 + i) * 0.18; }, now() { const l = clamp(this.load + this.wobble(0) * 0.06), used = 5 + 10.7 * clamp(this.load * 1 + 0.2) + this.wobble(2) * 0.15; return { cpu: Math.round(4 + 94 * l), gpu: Math.round(2 + 90 * clamp(this.load ** 1.6 + this.wobble(1) * 0.05)), heat: Math.round(36 + 60 * clamp(this.load + this.wobble(3) * 0.015)), used: Math.min(used, 15.7), total: 16 }; } };
