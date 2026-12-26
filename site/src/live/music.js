// Three short pieces, played note by note by the browser itself. Every note follows from the time alone, so you can jump anywhere.
import { clamp } from './kit.js';
export const songs = [
  { title: 'Evening Drive', bpm: 92, bars: 40, root: 45, chords: [[0, 7, 12, 16], [-4, 3, 8, 12], [3, 10, 15, 19], [-2, 5, 10, 14]], line: [0, 2, 1, 3, 2, 1, 3, 2], beat: true, wave: 'triangle', tone: [180, 118, 112], art(x) { const g = x.createLinearGradient(0, 0, 0, 320); g.addColorStop(0, '#faad5c'); g.addColorStop(1, '#b8618c'); x.fillStyle = g; x.fillRect(0, 0, 320, 320); x.fillStyle = '#fff0c7'; x.beginPath(); x.arc(160, 160, 75, 0, 7); x.fill(); x.fillStyle = '#3b335e'; x.fillRect(0, 220, 320, 100); } },
  { title: 'Night Ferry', bpm: 72, bars: 30, root: 38, chords: [[0, 7, 12, 15], [5, 12, 15, 20], [-4, 3, 8, 15], [-2, 5, 10, 14]], line: [3, 1, 2, 0, 2, 1, 3, 1], beat: false, wave: 'sine', tone: [52, 112, 140], art(x) { const g = x.createLinearGradient(0, 0, 0, 320); g.addColorStop(0, '#122154'); g.addColorStop(1, '#21738c'); x.fillStyle = g; x.fillRect(0, 0, 320, 320); x.fillStyle = '#e0f2ff'; x.beginPath(); x.arc(220, 90, 42, 0, 7); x.fill(); for (let i = 0; i < 5; i++) { x.fillStyle = `rgba(255,255,255,${0.5 - i * 0.08})`; x.beginPath(); x.roundRect(125 + i * 13 - (i % 2) * 22, 206 + i * 22, 190 - i * 26, 7, 4); x.fill(); } } },
  { title: 'First Snow', bpm: 108, bars: 44, root: 43, chords: [[0, 7, 12, 16], [5, 9, 12, 21], [-3, 4, 9, 12], [-5, 2, 7, 14]], line: [0, 3, 2, 3, 1, 3, 2, 3], beat: true, wave: 'triangle', tone: [150, 170, 200], art(x) { const g = x.createLinearGradient(0, 0, 0, 320); g.addColorStop(0, '#8ea8cc'); g.addColorStop(1, '#e8edf4'); x.fillStyle = g; x.fillRect(0, 0, 320, 320); for (const [a, b, c, f] of [[90, 120, 130, '#5d7698'], [230, 80, 170, '#46607f']]) { x.fillStyle = f; x.beginPath(); x.moveTo(a - c, 260); x.lineTo(a, b); x.lineTo(a + c, 260); x.fill(); x.fillStyle = '#fff'; x.beginPath(); x.moveTo(a - c * 0.3, b + 0.3 * (260 - b)); x.lineTo(a, b); x.lineTo(a + c * 0.3, b + 0.3 * (260 - b)); x.lineTo(a + c * 0.1, b + 0.22 * (260 - b)); x.lineTo(a - c * 0.08, b + 0.34 * (260 - b)); x.fill(); } x.fillStyle = '#f7f9fc'; x.fillRect(0, 258, 320, 62); x.fillStyle = '#fff'; for (let i = 0; i < 40; i++) { x.beginPath(); x.arc((i * 83) % 320, (i * 57) % 250, 2 + (i % 3), 0, 7); x.fill(); } } },
];
for (const s of songs) { s.length = Math.round(s.bars * 4 * 60 / s.bpm); s.cover = document.createElement('canvas'); s.cover.width = s.cover.height = 320; s.art(s.cover.getContext('2d')); }
let ac = null, out = null, echo = null, noise = null, bus = null, timer = 0, ahead = 0;
export const player = { song: 0, at: 0, from: 0, on: false, loud: 0.7 };
export const song = () => songs[player.song], time = () => clamp(player.on && ac ? player.at + Math.max(ac.currentTime - player.from, 0) : player.at, 0, song().length);
/// Sound may only begin after a click, so nothing is set up before that.
export function sound() {
  if (ac) { ac.resume(); return ac; } const C = window.AudioContext ?? window.webkitAudioContext; if (!C) return null; ac = new C(); out = ac.createGain(); out.gain.value = player.loud; const press = ac.createDynamicsCompressor(); out.connect(press); press.connect(ac.destination);
  echo = ac.createDelay(1); echo.delayTime.value = 0.33; const again = ac.createGain(); again.gain.value = 0.34; const dull = ac.createBiquadFilter(); dull.frequency.value = 1900; echo.connect(dull); dull.connect(again); again.connect(echo); again.connect(out);
  noise = ac.createBuffer(1, ac.sampleRate, ac.sampleRate); const d = noise.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; ac.resume(); return ac;
}
const hz = (n) => 440 * 2 ** ((n - 69) / 12);
function tone(at, note, length, wave, loud, cut, wet, slow = 0.008) { const o = ac.createOscillator(), g = ac.createGain(), f = ac.createBiquadFilter(); o.type = wave; o.frequency.value = hz(note); f.frequency.value = cut; g.gain.setValueAtTime(0.0001, at); g.gain.linearRampToValueAtTime(loud, at + slow); g.gain.exponentialRampToValueAtTime(0.0001, at + length); o.connect(f); f.connect(g); g.connect(bus); if (wet) g.connect(bus.wet); o.start(at); o.stop(at + length + 0.05); }
function hush(at, length, loud, cut) { const s = ac.createBufferSource(), g = ac.createGain(), f = ac.createBiquadFilter(); s.buffer = noise; f.type = 'highpass'; f.frequency.value = cut; g.gain.setValueAtTime(loud, at); g.gain.exponentialRampToValueAtTime(0.0001, at + length); s.connect(f); f.connect(g); g.connect(bus); s.start(at, (at * 7) % 0.5, length + 0.05); }
function thud(at) { const o = ac.createOscillator(), g = ac.createGain(); o.frequency.setValueAtTime(130, at); o.frequency.exponentialRampToValueAtTime(42, at + 0.12); g.gain.setValueAtTime(0.5, at); g.gain.exponentialRampToValueAtTime(0.0001, at + 0.3); o.connect(g); g.connect(bus); o.start(at); o.stop(at + 0.35); }
/// One eighth of a bar.
function step(s, n, at) {
  const bar = Math.floor(n / 8), i = n % 8, chord = s.chords[bar % 4], eighth = 30 / s.bpm, last = bar >= s.bars - 2, full = bar >= 4 && !last;
  if (i === 0) { for (const c of chord) tone(at, s.root + 12 + c, eighth * 8.6, 'triangle', 0.05, 900, true, eighth * 1.5); tone(at, s.root - 12 + chord[0] + (chord[0] < 0 ? 12 : 0), eighth * 5, 'sine', 0.26, 500, false, 0.02); }
  if (bar >= 2 && (!last || i === 0)) { const k = s.line[(i + (bar % 8 === 7 ? 3 : 0)) % 8]; tone(at, s.root + 24 + chord[k], eighth * 2.6, s.wave, i % 4 === 0 ? 0.13 : 0.09, 2600, true); }
  if (bar % 8 > 3 && full && (i === 0 || i === 3 || i === 6)) tone(at, s.root + 36 + chord[(bar + i) % 4], eighth * 3.5, 'sine', 0.07, 4000, true, 0.02);
  if (s.beat && full) { if (i === 0 || i === 5) thud(at); if (i === 2 || i === 6) hush(at, 0.13, 0.09, 1600); hush(at, 0.04, i % 2 ? 0.02 : 0.035, 7000); }
}
function silence() { clearInterval(timer); if (!bus) return; const b = bus; bus = null; b.gain.setTargetAtTime(0, ac.currentTime, 0.025); b.wet.gain.setTargetAtTime(0, ac.currentTime, 0.025); setTimeout(() => { b.disconnect(); b.wet.disconnect(); }, 300); }
function begin() {
  if (!sound()) return; silence(); bus = ac.createGain(); bus.connect(out); bus.wet = ac.createGain(); bus.wet.gain.value = 0.4; bus.wet.connect(echo); const s = song(), eighth = 30 / s.bpm; if (player.at >= s.length - 0.2) player.at = 0; player.from = ac.currentTime + 0.06; ahead = Math.ceil(player.at / eighth - 1e-6);
  // Far enough ahead for a tab in the background, which only wakes up once a second.
  const fill = () => { const now = time(); if (now >= s.length) return change(1); while (ahead < s.bars * 8 && ahead * eighth < now + 1.6) { const at = player.from + ahead * eighth - player.at; step(s, ahead++, Math.max(at, ac.currentTime)); } }; fill(); timer = setInterval(fill, 250);
}
export function toggle() { if (player.on) { player.at = time(); player.on = false; silence(); } else { player.on = true; begin(); if (!ac) player.on = false; } }
export function seek(s) { player.at = clamp(s, 0, song().length - 0.5); if (player.on) begin(); }
export function change(by) { player.song = (player.song + by + songs.length) % songs.length; player.at = 0; if (player.on) begin(); }
export function louder(by) { player.loud = clamp(Math.round((player.loud + by) * 10) / 10, 0, 1); if (out) out.gain.setTargetAtTime(player.loud, ac.currentTime, 0.03); player.said = performance.now(); }
/// Two soft bells, when a timer is over.
export function chime() { if (!ac || ac.state !== 'running') return; const keepBus = bus; bus = ac.createGain(); bus.connect(out); bus.wet = ac.createGain(); bus.wet.connect(echo); const t = ac.currentTime + 0.05; [[0, 76], [0.22, 81], [0.9, 76], [1.12, 81]].forEach(([d, n]) => tone(t + d, n, 1.4, 'sine', 0.3, 6000, true)); bus = keepBus; }
