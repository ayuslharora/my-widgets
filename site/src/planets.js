// The planets of the Orbital widget, lifted out of the glass. Directions are real, from NASA's orbit tables, as in Sources/Planets.swift.
import * as THREE from 'three';
import { angles } from './live/orbits.js';
const names = ['mercury', 'venus', 'earth', 'mars', 'jupiter', 'saturn', 'uranus', 'neptune'], far = [19, 27, 35.5, 43, 53, 62.5, 70.5, 77], big = [5, 8, 9, 6.6, 16, 12, 9.5, 9.5];
export function planets() {
  const g = new THREE.Group(), load = new THREE.TextureLoader(), tex = (n) => { const t = load.load(`/planets/${n}.webp`); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; }, flat = new THREE.PlaneGeometry(1, 1);
  const balls = names.map((n, i) => { const m = new THREE.Mesh(flat, new THREE.ShaderMaterial({ transparent: true, depthWrite: true, uniforms: { map: { value: tex(n) }, sun: { value: new THREE.Vector2() }, power: { value: 0 } }, vertexShader: 'varying vec2 v; void main(){ v = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: 'varying vec2 v; uniform sampler2D map; uniform vec2 sun; uniform float power; void main(){ vec4 c = texture2D(map, v); if (c.a < .5) discard; float d = distance(v, vec2(.5) + sun * .42); c.rgb *= mix(1.25, .1, smoothstep(.3, 1., d)); gl_FragColor = vec4(c.rgb * power, c.a);\n#include <colorspace_fragment>\n}' })); m.scale.setScalar(big[i] * 0.0112); g.add(m); return m; });
  const ring = new THREE.Mesh(flat, new THREE.MeshBasicMaterial({ map: tex('rings'), transparent: true, side: THREE.DoubleSide, depthWrite: false })); ring.scale.setScalar(12 * 2.35 * 0.0112); ring.rotation.set(-1.2, 0.28, 0); g.add(ring);
  const lean = 14 * Math.PI / 180, q = new THREE.Quaternion(), pq = new THREE.Quaternion(); let days = 0, goal = 0;
  return { group: g, year() { goal += 365.25; }, update(dt, cam, power, lift) {
    days = Math.abs(goal - days) < 0.05 ? goal : days + Math.min((goal - days) * dt * 1.6, 160 * dt); g.visible = power > 0.01; if (!g.visible) return; g.getWorldQuaternion(pq).invert(); cam.getWorldQuaternion(q).premultiply(pq);
    angles(Date.now() + days * 86400000).forEach((a, i) => { const r = far[i] * 0.01, x = Math.cos(a) * r, y = Math.sin(a) * r * 0.56, near = -Math.sin(a), b = balls[i], X = x * Math.cos(lean) - y * Math.sin(lean), Y = x * Math.sin(lean) + y * Math.cos(lean), l = Math.hypot(X, Y) || 1; b.position.set(X, Y, 0.03 + (0.2 + 0.46 * (near + 1) * far[i] / 77) * lift); b.quaternion.copy(q); b.material.uniforms.sun.value.set(-X / l, -Y / l); b.material.uniforms.power.value = power; }); ring.position.copy(balls[5].position); ring.material.opacity = power;
  } };
}
