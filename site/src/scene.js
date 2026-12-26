// A dark room. The widgets are slabs of black glass, and they are the only thing giving light.
import * as THREE from 'three';
import { planets } from './planets.js';
import { widgets, draw as sketch, target } from './live/views.js';

const wideW = 3.44, high = 1.64, deep = 0.2, clamp = (v, a, b) => Math.min(Math.max(v, a), b), mix = (a, b, k) => a + (b - a) * k, ease = (k) => k * k * k * (k * (k * 6 - 15) + 10), out = (k) => 1 - (1 - clamp(k, 0, 1)) ** 4;
const WIDE = new Set(['playing', 'youtube', 'system', 'memory', 'count-flip', 'next', 'pomodoro', 'claude-today', 'fortune', 'timer', 'stopwatch', 'codex-today', 'today', 'claude-code', 'screen-time']), STILL = new Set(['memory', 'count-flip', 'screen-time', 'count-number']);

function outline(w, h, r, S = THREE.Shape) { const s = new S(), x = w / 2, y = h / 2, k = r * 0.36; s.moveTo(-x + r, -y); s.lineTo(x - r, -y); s.bezierCurveTo(x - k, -y, x, -y + k, x, -y + r); s.lineTo(x, y - r); s.bezierCurveTo(x, y - k, x - k, y, x - r, y); s.lineTo(-x + r, y); s.bezierCurveTo(-x + k, y, -x, y - k, -x, y - r); s.lineTo(-x, -y + r); s.bezierCurveTo(-x, -y + k, -x + k, -y, -x + r, -y); return s; }
function shapes(w) {
  const b = 0.035, body = new THREE.ExtrudeGeometry(outline(w - b * 2 + 0.06, high - b * 2 + 0.06, 0.25), { depth: deep, bevelEnabled: true, bevelSize: b, bevelThickness: b, bevelSegments: 5, curveSegments: 20 }); body.translate(0, 0, -deep - b);
  const face = new THREE.ShapeGeometry(outline(w, high, 0.24), 20), p = face.attributes.position, uv = face.attributes.uv; for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + 0.5, p.getY(i) / high + 0.5); face.translate(0, 0, 0.0015); return { body, face, w };
}

export function build(host, still, features) {
  const small = matchMedia('(max-width: 820px)').matches, gl = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' }); gl.setPixelRatio(Math.min(devicePixelRatio, 2)); gl.toneMapping = THREE.NoToneMapping; host.append(gl.domElement);
  const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(28, 1, 0.1, 80); scene.background = new THREE.Color('#000');
  // Long soft lamps you never see, only their reflections running along the edges.
  const studio = new THREE.Scene(), lamp = (w, h, x, y, z, v) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ color: new THREE.Color(v, v, v * 1.04), side: THREE.DoubleSide })); m.position.set(x, y, z); m.lookAt(0, 0, 0); studio.add(m); };
  lamp(14, 0.9, 0, 9, 1, 14); lamp(0.8, 9, -9, 2, 3, 7); lamp(0.5, 9, 9, 2, 1, 9); lamp(1.1, 14, 7.5, 5, 9, 0.9); lamp(0.35, 14, 9.6, 5, 9, 0.7); lamp(9, 0.4, 0, -7, 3, 1.2); const pm = new THREE.PMREMGenerator(gl); scene.environment = pm.fromScene(studio, 0.012).texture;

  const forms = { wide: shapes(wideW), square: shapes(high) }, films = {}, max = gl.capabilities.getMaxAnisotropy();
  // The big slabs run the widgets themselves. The small ones around them, and the wall, show films of them.
  function alive(name) {
    const w = widgets[name], c = document.createElement('canvas'), k = small ? 2 : 3; c.width = w.w * k; c.height = 164 * k; const x = c.getContext('2d'), map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace; map.anisotropy = max; map.generateMipmaps = true; map.minFilter = THREE.LinearMipmapLinearFilter; const f = { name, live: true, wide: w.w > 200, tone: new THREE.Color('#223'), map, last: -99, rest() {}, again() {} };
    f.play = () => { const now = performance.now(); if (now - f.last < 30) return; f.last = now; x.setTransform(k, 0, 0, k, 0, 0); sketch(name, x); map.needsUpdate = true; }; f.play(); return f;
  }
  function film(name, live) {
    if (live && widgets[name]) return films[`${name}!`] ??= alive(name);
    if (films[name]) return films[name]; const f = films[name] = { name, wide: WIDE.has(name), lit: 0, tone: new THREE.Color('#223') };
    const set = (t) => { t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = max; t.generateMipmaps = true; t.minFilter = THREE.LinearMipmapLinearFilter; return t; };
    f.still = set(new THREE.TextureLoader().load(`/film/${name}.jpg`, (t) => { const c = document.createElement('canvas'); c.width = c.height = 1; const x = c.getContext('2d'); x.drawImage(t.image, 0, 0, 1, 1); const [r, g, b] = x.getImageData(0, 0, 1, 1).data; f.tone.setRGB(r / 255, g / 255, b / 255, THREE.SRGBColorSpace); draw(0); })); f.map = f.still;
    f.play = () => { if (still || STILL.has(name)) return; if (!f.video) { const v = f.video = document.createElement('video'); v.muted = v.loop = v.playsInline = true; v.preload = 'auto'; v.src = `/film/${name}.mp4`; v.addEventListener('playing', () => { f.moving ??= set(new THREE.VideoTexture(v)); f.map = f.moving; }, { once: true }); if (name === 'fortune') v.loop = false; } if (f.video.paused && !f.video.ended) f.video.play().catch(() => {}); };
    f.rest = () => { if (f.video && !f.video.paused) f.video.pause(); }; f.again = () => { if (f.video) { f.video.currentTime = 0; f.video.play().catch(() => {}); } }; return f;
  }
  const slabs = []; function slab(name, live) {
    const g = new THREE.Group(), body = new THREE.Mesh(forms.wide.body, new THREE.MeshPhysicalMaterial({ color: '#030304', roughness: 0.1, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.04, envMapIntensity: 1 })), face = new THREE.Mesh(forms.wide.face, new THREE.MeshPhysicalMaterial({ color: '#000', roughness: 0.16, clearcoat: 1, clearcoatRoughness: 0.03, emissive: '#fff', envMapIntensity: 0.55 })); g.add(body, face); scene.add(g);
    const s = { g, body, face, power: 1, spin: 0, to: 0, next: null, alpha: 1, show(f) { s.film = f; const k = forms[f.wide ? 'wide' : 'square']; body.geometry = k.body; face.geometry = k.face; s.w = k.w; } }; s.show(film(name, live)); body.userData.slab = face.userData.slab = s; slabs.push(s); return s;
  }

  // The floor is polished black stone. It reflects each slab, sharp where it nearly touches and softer further away.
  const N = 5, floor = new THREE.Mesh(new THREE.PlaneGeometry(60, 40).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: false, uniforms: { map: { value: Array(N).fill(null) }, inv: { value: Array.from({ length: N }, () => new THREE.Matrix4()) }, size: { value: Array.from({ length: N }, () => new THREE.Vector2(1, 1)) }, power: { value: Array(N).fill(0) }, film: { value: Array(N).fill(0) } },
    vertexShader: 'varying vec3 w; void main(){ vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }',
    fragmentShader: `varying vec3 w; uniform sampler2D map[${N}]; uniform mat4 inv[${N}]; uniform vec2 size[${N}]; uniform float power[${N}]; uniform float film[${N}];
      float hash(vec2 p){ p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.5); return fract(p.x * p.y); }
      vec3 look(sampler2D m, mat4 i, vec2 h, float pw, float fm, vec3 o, vec3 d){ if (pw < .003) return vec3(0.); vec3 a = (i * vec4(o, 1.)).xyz, b = (i * vec4(d, 0.)).xyz; if (b.z > -.0001) return vec3(0.); float t = -a.z / b.z; if (t < 0.) return vec3(0.); vec2 p = a.xy + b.xy * t; float s = .012 + t * .085; vec2 q = abs(p) - h; float e = smoothstep(s, -s, max(q.x, q.y)); if (e <= 0.) return vec3(0.); vec2 uv = clamp(p / h * .5 + .5, .01, .99); float l = clamp(log2(s * 420.), 0., 7.); vec3 c = vec3(0.); for (int k = 0; k < 5; k++){ float an = float(k) * 1.2566; c += textureLod(m, uv + vec2(cos(an), sin(an)) * s * .28 / h, l).rgb; } c *= .2; c = mix(c, pow(c, vec3(2.2)), fm); return c * e * pw / (1. + t * .55); }
      void main(){ vec3 v = normalize(w - cameraPosition), g = vec3(hash(floor(w.xz * 220.)) - .5, 0., hash(floor(w.zx * 220. + 9.)) - .5) * .012, d = reflect(v, normalize(vec3(0., 1., 0.) + g)); float fres = mix(.5, 1., pow(1. - max(dot(-v, vec3(0., 1., 0.)), 0.), 3.)); vec3 c = vec3(0.);
        ${Array.from({ length: N }, (_, k) => `c += look(map[${k}], inv[${k}], size[${k}], power[${k}], film[${k}], w, d);`).join('\n        ')}
        gl_FragColor = vec4(c * fres, 1.); gl_FragColor.rgb += (hash(gl_FragCoord.xy) - .5) / 400.;
        #include <colorspace_fragment>
      }` })); scene.add(floor);
  const blank = new THREE.DataTexture(new Uint8Array(4), 1, 1); blank.needsUpdate = true;

  // First picture: the main slab with the others behind it. After that, one at a time.
  const main = features.map((f) => slab(f, true)), extra = (small ? [['weather', -0.6, 1.2, 0, 0.12], ['orbital', 0.6, 1.2, 0, -0.12]] : [['weather', -2.78, 0, -0.15, 0.26], ['orbital', 2.78, 0, -0.15, -0.26], ['next', -5.25, 0, -1.15, 0.46], ['system', 5.25, 0, -1.15, -0.46], ['clock', -7.6, 0, -2.7, 0.6], ['count-flower', 7.6, 0, -2.7, -0.6]]).map(([n, x, y, z, r]) => Object.assign(slab(n), { at: [x, y, z, r] }));
  const sky = planets(), home = main[features.indexOf('orbital-bare')]; home.g.add(sky.group);
  // The last stop: every widget on one curved wall around you, with room for the words in the middle.
  const wall = [], shown = ['claude-today', 'clock', 'next', 'weather-snow', 'system', 'month', 'playing', 'count-tide', 'youtube', 'storage', 'pomodoro', 'count-moon', 'timer', 'weather', 'count-flip', 'battery', 'codex-today', 'count-beads', 'stopwatch', 'orbital', 'today', 'cookie', 'screen-time', 'count-flower', 'claude-code', 'weather-rain'];
  function raise() {
    if (wall.length) return; const tall = wide < 0.95, rows = 6, gap = 0.2, rad = tall ? 19 : 19.5; let n = 0;
    for (let r = 0; r < rows; r++) { const y = (r - (rows - 1) / 2) * (high + gap) * -1 + 1.9, mid = r === 2 || r === 3, edge = tall ? 3 : 9.4, from = mid ? 4.5 : 0; if (tall && mid) continue;
      for (const sign of mid ? [-1, 1] : [1]) { let x = mid ? from : -edge - (r % 2) * 0.9; const end = mid ? edge + 1.5 : edge + 1.2; while (x < end) { const s = slab(shown[n++ % shown.length]), a = (x + s.w / 2) * sign / rad; Object.assign(s, { arc: a, y, order: Math.abs(a) * 1.1 + r * 0.12, rad }); wall.push(s); x += s.w + gap; } } }
  }
  const rise = high / 2 + 0.05;
  let p = 0, want = 0, t = still ? 9 : 0, wide = 1, aim = [0, 0], look = [0, 0], on = true, last = performance.now(), pull = 0, held = 0;
  const size = () => { const w = host.clientWidth, h = host.clientHeight; gl.setSize(w, h, false); cam.aspect = wide = w / h; cam.updateProjectionMatrix(); draw(0); };
  function draw(dt) {
    if (!floor.parent || !gl) return; p = still ? want : p + (want - p) * (1 - Math.exp(-dt * 6)); if (Math.abs(p - want) < 0.0003) p = want; if (!still) t += dt; pull += (held - pull) * Math.min(dt * 5, 1); for (const i of [0, 1]) look[i] += (aim[i] - look[i]) * Math.min(dt * 3.5, 1);
    const tall = wide < 0.95, i0 = Math.floor(p), at = i0 + ease(clamp((p - i0 - 0.14) / 0.72, 0, 1)), go = clamp(at, 0, 1), n = features.length;
    const side = tall ? 0 : clamp(wide * 0.86, 0.9, 1.5), far = tall ? 10.6 : mix(clamp(16.2 / wide, 8.6, 14), clamp(13.2 / wide, 7.6, 11), go); cam.position.set(look[0] * 0.35, mix(tall ? 1.9 : 1.75, 1.35, go) - look[1] * 0.16, far); cam.lookAt(0, tall ? mix(2.12, -0.1, go) : mix(1.42, 0.86, go), 0);
    main.forEach((s, k) => {
      const d = at - (k + 1), first = k === 0 ? 1 - go : 0, near = 1 - Math.min(Math.abs(d), 1); let x = side - d * (tall ? 4.4 : 5.6), z = -Math.abs(d) * 3.2, turn = -0.2 - d * 0.75, lift = 0; if (first) { x = mix(x, 0, first); z = mix(-Math.abs(d + go * 0) * 0, 0.35, first); if (k === 0) { x = side * go; z = mix(0, 0.35, first); turn = mix(-0.2, 0, first); } }
      s.spin += (s.to - s.spin) * (1 - Math.exp(-dt * 5)); if (still) s.spin = s.to; if (s.next && s.to - s.spin < Math.PI) { s.show(s.next); s.next = null; s.film.play(); if (s.film.name === 'fortune') s.film.again(); }
      const grow = s.film.wide ? (tall ? 0.66 : 1) : tall ? 1.15 : 1.32; s.g.scale.setScalar(grow); s.g.position.set(x, rise * grow + lift, z); s.g.rotation.set(look[1] * 0.05 * near, turn - (s === home ? 0.24 * near : 0) + s.spin + look[0] * 0.16 * near + (k + 1 === Math.round(at) || first ? pull : 0), 0); s.power = (k === 0 && first ? 1 : near ** 1.4) * out((t - 0.25) / 1.6); s.g.visible = s.power > 0.004;
    });
    extra.forEach((s, k) => { const [x, y, z, r] = s.at, off = go; const sz = tall ? 0.66 : 1; s.g.scale.setScalar(sz); s.g.position.set(x * (1 + off * 1.1), y + rise * sz, z - off * 3); s.g.rotation.set(look[1] * 0.04, r + look[0] * 0.1, 0); s.power = (1 - off) ** 2 * out((t - 0.7 - k * 0.16) / 1.4) * (tall ? 1 : 0.85); s.g.visible = off < 0.985; });
    // The wall comes on in a wave, from the middle outwards.
    const last = clamp(at - n, 0, 1); if (last > 0.02) raise(); if (last > 0.55 && !wall.on) wall.on = t; if (last < 0.3) wall.on = 0; if (wall.length) for (const s of wall) { const a = s.arc + look[0] * 0.03 + (still ? 0 : Math.sin(t * 0.12) * 0.012), back = (1 - last) * 7; s.g.visible = last > 0.03; s.g.position.set(Math.sin(a) * s.rad, s.y, far - Math.cos(a) * s.rad - back); s.g.rotation.set(0, -a, 0); s.power = still ? last : wall.on ? out((t - wall.on - s.order * 1.3) / 0.9) * last * 0.92 : 0; s.wall = true; }
    if (last > 0) { cam.position.y = mix(cam.position.y, 1.9, last); cam.lookAt(0, mix(tall ? -0.1 : 0.86, 1.9, last), 0); floor.visible = last < 0.5; } else floor.visible = true;
    sky.update(dt, cam, home.power * (home.g.visible ? 1 : 0), out(1 - Math.abs(at - 1 - main.indexOf(home)) * 1.6));
    let rolling = 0; const lit = []; for (const s of slabs) { const f = s.film, m = s.face.material; if (s.g.visible && s.power > 0.02 && (!s.wall || Math.abs(s.arc) < 0.44 && rolling++ < 12)) f.used = true; if (m.emissiveMap !== f.map) { const same = !!m.emissiveMap && !!m.emissiveMap.isVideoTexture === !!f.map.isVideoTexture; m.emissiveMap = f.map; if (!same) m.needsUpdate = true; } m.emissiveIntensity = s.power; m.envMapIntensity = s.power * 0.42; s.body.material.envMapIntensity = s.power; s.body.material.emissive.copy(f.tone); s.body.material.emissiveIntensity = s.power * 0.07; if (s.g.visible && s.power > 0.02 && s.g.position.y < 1.15) lit.push(s); }
    for (const f of Object.values(films)) { if (f.used && on) f.play(); else f.rest(); f.used = false; }
    lit.sort((a, b) => b.power - a.power); const u = floor.material.uniforms; for (let k = 0; k < N; k++) { const s = lit[k]; u.power.value[k] = s ? s.power : 0; u.map.value[k] = s ? s.film.map : blank; u.film.value[k] = s?.film.map.isVideoTexture ? 1 : 0; if (s) { s.g.updateMatrixWorld(); u.inv.value[k].copy(s.g.matrixWorld).invert(); u.size.value[k].set(s.w / 2, high / 2); } }
    gl.render(scene, cam);
  }
  // Lighter on the GPU: fewer pixels if a Mac can't keep up, half the pictures when nobody is touching the page, none when it is out of sight.
  let slow = 0, seen = 0, ratio = gl.getPixelRatio(), idle = 0, skip = false; const stir = () => { idle = 0; }; for (const k of ['pointermove', 'scroll', 'keydown', 'pointerdown']) addEventListener(k, stir, { passive: true });
  function loop(ms) { if (!on) return; requestAnimationFrame(loop); const gap = ms - last; if (idle > 5000 && gap < 30) return; idle += gap; last = ms; if (idle < 5000 && ++seen > 50) { slow = slow * 0.95 + (gap > 24 ? 0.05 : 0); if (slow > 0.6 && ratio > 1) { slow = seen = 0; ratio = Math.max(1, ratio - 0.4); gl.setPixelRatio(ratio); size(); } } draw(Math.min(gap / 1000, 0.1)); }
  const ray = new THREE.Raycaster();
  const api = {
    go(v) { want = clamp(v, 0, features.length + 1); if (still) draw(0); }, jump(v) { want = p = clamp(v, 0, features.length + 1); }, aim(a, b) { if (!still) aim = [a, b]; }, pull(v) { held = v; }, count: features.length,
    hit(e) { const r = gl.domElement.getBoundingClientRect(); ray.setFromCamera(new THREE.Vector2((e.clientX - r.left) / r.width * 2 - 1, 1 - (e.clientY - r.top) / r.height * 2), cam); const h = ray.intersectObjects(main.map((m) => m.face).filter((m) => m.parent.visible))[0], s = h?.object.userData.slab; if (!s) return null; const f = s.film, x = h.uv.x * s.w * 100, y = (1 - h.uv.y) * 164; return { k: main.indexOf(s), name: f.live ? f.name : null, x, y, button: f.live && target(f.name, x, y) }; },
    swap(k, name) { const s = main[k]; s.next = film(name, true); s.next.play(); s.to += Math.PI * 2; if (still) draw(0); }, year: () => sky.year(),
    run(v) { if (v === on) return; on = v; if (on && !still) { last = performance.now(); requestAnimationFrame(loop); } else if (!on) for (const f of Object.values(films)) f.rest(); },
  };
  size(); addEventListener('resize', size); if (!still) requestAnimationFrame(loop); return api;
}
