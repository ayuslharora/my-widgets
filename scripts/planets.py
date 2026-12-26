"""Paints the planets and the sun from noise. Usage: python3 scripts/planets.py Resources/planets"""
import os, sys
import numpy as np
from PIL import Image
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
N = 192; SS = 2; M = N * SS

def grid(seed): return np.random.default_rng(seed).random((32, 32, 32))
def noise(p, seed, f):
    g = grid(seed); q = p * f + 100; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = np.where(a, t[..., 0], 1 - t[..., 0]) * np.where(b, t[..., 1], 1 - t[..., 1]) * np.where(c, t[..., 2], 1 - t[..., 2])
                r = r + w * g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
    return r
def fbm(p, seed, f=2.0, n=5): return sum(noise(p, seed + k, f * 2 ** k) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))
def ramp(v, stops):
    xs = [s[0] for s in stops]; return np.stack([np.interp(v, xs, [s[1][c] for s in stops]) for c in range(3)], -1)
def mix(a, b, t): t = np.clip(t, 0, 1)[..., None]; return a * (1 - t) + b * t
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
y, x = np.mgrid[0:M, 0:M]; x = (x + .5) / M * 2 - 1; y = (y + .5) / M * 2 - 1
R2 = x * x + y * y; z = np.sqrt(np.clip(1 - R2, 0, 1)); P = np.stack([x, y, z], -1)
def lean(deg): a = np.radians(deg); return np.stack([x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a), z], -1)
def save(name, col, limb=0.45):
    col = col * (1 - limb + limb * z[..., None] ** 0.6)
    a = np.clip((1 - np.sqrt(R2)) * M / 2, 0, 1) * 255
    im = Image.fromarray(np.dstack([np.clip(col, 0, 255), a]).astype(np.uint8), "RGBA")
    im.resize((N, N), Image.LANCZOS).save(f"{out}/{name}.png", optimize=True)
def craters(p, seed, n, size):
    r = np.random.default_rng(seed); s = np.zeros(p.shape[:2])
    for _ in range(n):
        v = r.normal(size=3); v[2] = abs(v[2]); v /= np.linalg.norm(v); w = size * (0.4 + r.random() ** 3 * 1.6); d = np.linalg.norm(p - v, axis=-1) / w
        s += np.where(d < 1, -0.35 * (1 - d ** 4), 0) + 0.45 * np.exp(-((d - 1.05) / 0.13) ** 2)
    return s
p = P; v = fbm(p, 1, 3)
save("mercury", ramp(v, [(.25, rgb("5f554d")), (.5, rgb("9c8d80")), (.75, rgb("cfc0b0"))]) * (1 + 0.55 * craters(p, 4, 70, .13))[..., None])
p = lean(12); w = fbm(p, 20, 2); q = np.stack([p[..., 0] * .5 + w * .9, p[..., 1] * 2.6 + w * 1.3, p[..., 2] * .5], -1)
save("venus", ramp(fbm(q, 24, 1.8), [(.25, rgb("a8703a")), (.45, rgb("d9a765")), (.6, rgb("f0d199")), (.8, rgb("fff0cf"))]))
p = lean(20); h = fbm(p, 47, 1.7, 6); lat = np.abs(p[..., 1]); dry = fbm(p, 55, 3)
sea = ramp(h, [(.3, rgb("0b2f5e")), (.5, rgb("1f6f9f")), (.53, rgb("3fa3b8"))]); land = mix(ramp(dry, [(.35, rgb("2f6b38")), (.5, rgb("6f8f45")), (.65, rgb("c0a468"))]), rgb("8a7a5a"), (h - .62) * 6)
c = mix(sea, land, (h - .52) * 60); c = mix(c, rgb("f4f8fb"), (lat + (h - .5) * .5 - .84) * 14)
cl = fbm(np.stack([p[..., 0] * 1.1 + fbm(p, 63, 2) * .8, p[..., 1] * 2.4, p[..., 2]], -1), 60, 2.4, 6); save("earth", mix(c, rgb("ffffff"), (cl - .54) * 7))
p = lean(24); v = fbm(p, 71, 2, 6); c = ramp(v, [(.28, rgb("6b2d1c")), (.46, rgb("b4532e")), (.6, rgb("dc8350")), (.78, rgb("f0b483"))]) * (1 + .22 * craters(p, 9, 30, .1))[..., None]
save("mars", mix(c, rgb("f6efe8"), (-p[..., 1] + (v - .5) * .3 - .9) * 16))
def bands(p, seed, stops, wild, tight):
    f = fbm(np.stack([p[..., 0] * 1.4, p[..., 1] * 5, p[..., 2] * 1.4], -1), seed, 2, 6) - .5
    lat = p[..., 1] + f * wild; cols = np.array([rgb(s) for s in stops]); n = len(cols); t = np.clip((lat + 1) / 2 * n - .5, 0, n - 1.001); i = t.astype(int); u = np.clip((t - i - .5) * tight + .5, 0, 1)[..., None]
    return cols[i] * (1 - u) + cols[np.minimum(i + 1, n - 1)] * u, f
p = lean(4); c, f = bands(p, 81, ["8f6f58", "b08a6c", "d9c0a0", "a86f4c", "ead9bf", "f6ead6", "b9774e", "8f5236", "efdcc0", "e2c6a2", "b58a68", "c9ad8c", "8a6c58"], .17, 1.8)
c *= (1 + f * .5)[..., None]; d = np.sqrt(((p[..., 0] - .34) / .21) ** 2 + ((p[..., 1] - .33) / .115) ** 2); c = mix(c, rgb("f3e3cb"), 1.6 * np.exp(-((d - 1.15) / .16) ** 2)); c = mix(c, rgb("c05a35") * (1 + .25 * np.cos(d * 9))[..., None], (1.05 - d) * 9); save("jupiter", c)
p = lean(0); c, f = bands(p, 91, ["9c8660", "c2a877", "dcc594", "cbb07c", "efdcae", "f7e9c4", "e2c892", "cfb27c", "ead6a6", "bfa473", "9d8560"], .05, 1.3); save("saturn", c * (1 + f * .16)[..., None])
p = lean(80); c, f = bands(p, 101, ["8fcfd3", "a6dfe0", "bdebe9", "b4e6e6", "98d6da"], .05, 1); save("uranus", c)
p = lean(22); c, f = bands(p, 111, ["1f3f8f", "2f5fc0", "3f7ade", "2c57b8", "3b74d8", "2a4fa6", "1d3a86"], .14, 1.2); d = np.sqrt(((p[..., 0] + .2) / .2) ** 2 + ((p[..., 1] - .25) / .1) ** 2); c = mix(c, rgb("16306f"), (1 - d) * 1.6)
s = fbm(np.stack([p[..., 0] * .8, p[..., 1] * 9, p[..., 2]], -1), 115, 2, 5); save("neptune", mix(c, rgb("eaf3ff"), (s - .66) * 7))
v = fbm(P, 121, 9, 4); g = fbm(P, 131, 2.4, 4); c = ramp(v * .65 + g * .35, [(.3, rgb("e8701c")), (.45, rgb("ffa838")), (.58, rgb("ffd873")), (.72, rgb("fff6d2"))]); c = mix(c, rgb("ff8a24"), (.42 - z) * 1.5); save("sun", c, .12)
# Saturn's rings from above. The app squashes them.
r = np.sqrt(R2) * 2.35; n = np.random.default_rng(6).random(400); grain = np.interp(r, np.linspace(1.2, 2.35, 400), np.convolve(n, np.ones(5) / 5, "same"))
al = np.interp(r, [1.22, 1.27, 1.5, 1.54, 1.93, 1.95, 2.02, 2.04, 2.26, 2.3], [0, .35, .5, .95, .95, .1, .1, .8, .7, 0]) * (.7 + .5 * grain)
col = mix(np.broadcast_to(rgb("b79c70"), (M, M, 3)), rgb("f6e7c4"), grain * 1.2)
Image.fromarray(np.dstack([col, np.clip(al, 0, 1) * 255]).astype(np.uint8), "RGBA").resize((N * 2, N * 2), Image.LANCZOS).save(f"{out}/rings.png", optimize=True)
# The sun's corona: fine streamers that fade outwards.
ang = np.arctan2(y, x); rr = np.sqrt(R2); q = np.stack([np.cos(ang) * 1.4, np.sin(ang) * 1.4, rr * .35], -1); s = fbm(q, 141, 3.2, 5); base = np.clip((1 - rr) / .66, 0, 1)
al = np.where(rr < .3, 1, base ** 2.3 * (.35 + 1.5 * np.clip(s - .32, 0, 1) * 2)); col = ramp(rr, [(.3, rgb("fff0c0")), (.5, rgb("ffb14d")), (1, rgb("e85f1f"))])
Image.fromarray(np.dstack([col, np.clip(al, 0, 1) * 235]).astype(np.uint8), "RGBA").resize((N * 2, N * 2), Image.LANCZOS).save(f"{out}/corona.png", optimize=True)
