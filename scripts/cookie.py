"""Bakes the fortune cookie, whole and in two halves. Usage: python3 scripts/cookie.py Resources/cookie"""
import os, sys
import numpy as np
from PIL import Image
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(3); G = rng.random((64, 64))
def noise(a, b, f):
    a = a * f + 50; b = b * f + 50; i = np.floor(a).astype(int); j = np.floor(b).astype(int); s = a - i; t = b - j; s = s * s * (3 - 2 * s); t = t * t * (3 - 2 * t); g = lambda p, q: G[p % 64, q % 64]
    return (g(i, j) * (1 - s) + g(i + 1, j) * s) * (1 - t) + (g(i, j + 1) * (1 - s) + g(i + 1, j + 1) * s) * t
def fbm(a, b, f, n=5): return sum(noise(a + k * 7, b, f * 2 ** k) * .5 ** k for k in range(n)) / sum(.5 ** k for k in range(n))
def turn(p, ax, deg):
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg)); x, y, z = p[..., 0], p[..., 1], p[..., 2]
    return np.stack({"x": (x, y * c - z * s, y * s + z * c), "y": (x * c + z * s, y, -x * s + z * c), "z": (x * c - y * s, x * s + y * c, z)}[ax], -1)
WIDE = np.radians(141)                      # half of what is left of the circle once the wafer is bent
def sheet(side, r, a, depth=0.0):
    """One layer of the folded wafer. a goes from -1 to 1 between the two halves of the fold, r from the pinch to the open rim."""
    q = np.sqrt(np.clip(1 - np.abs(a) ** 2.6, 0, 1)); ang = a * WIDE
    puff = .50 * q * np.sin(np.clip(r, 0, 1) * np.pi * .60) ** .8
    lip = .045 * np.sin(ang * 3 + side) + .03 * np.sin(ang * 7 + side * 2)
    z = side * (puff * (1 - .42 * r ** 4) + .02) + lip * r ** 5 * q
    R = r * (1 - .13 * q + (.05 if side > 0 else -.02) * q) ; R = R * (1 + .02 * np.sin(ang * 5 + side))
    z = z - side * depth
    return np.stack([np.sin(ang) * R, np.cos(ang) * R * .93, z + .22 * np.abs(a) ** 3 * r], -1)
def render(name, view, part=None, size=460, zoom=.80, shift=(0, 0)):
    SS = 2; M = size * SS; n, m = 1050, 1500
    r, a = np.meshgrid(np.linspace(.004, 1, n), np.linspace(-1, 1, m), indexing="ij"); pts = []; cols = []; keep = []
    L = np.array([-.42, .70, .58]); L /= np.linalg.norm(L); H = L + np.array([0, 0, 1]); H /= np.linalg.norm(H)
    for side in (1, -1):
        for skin in (0, 1):                 # the outside, and the inside a crust's thickness further in
            p = sheet(side, r, a, .035 * skin); bump = (fbm(r * np.sin(a * 3) * 3, r * np.cos(a * 3) * 3 + side, 3.2, 3) - .5) * .020 + (noise(r * np.sin(a * 3), r * np.cos(a * 3), 20) - .5) * .0022
            p = p + np.stack([0 * r, 0 * r, side * bump], -1)
            for ax, d in view: p = turn(p, ax, d)
            nn = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1)); nn /= np.linalg.norm(nn, axis=-1, keepdims=True) + 1e-9; nn = np.where(nn[..., 2:] < 0, -nn, nn)
            x, y = r * np.sin(a * 2.5), r * np.cos(a * 2.5); f = fbm(x, y + 3 * side, 2.2); fine = fbm(x, y + side, 11, 4)
            toast = np.clip((r - .70) / .30, 0, 1) ** 2.0 * (.55 + .8 * f) + np.clip(np.abs(a) - .86, 0, 1) * 3.0 * r + np.clip(f - .56, 0, 1) * 1.5 + np.clip(fine - .60, 0, 1) * 1.2
            toast = np.clip(toast, 0, 1)[..., None]
            base = np.array([250, 190, 98.]) * (1 - toast) + np.array([176, 84, 26.]) * toast
            lam = np.clip((nn * L).sum(-1), 0, 1); rim = np.clip(1 - nn[..., 2], 0, 1) ** 2.5; spec = np.clip((nn * H).sum(-1), 0, 1) ** 26
            light = .40 + .74 * lam
            if skin: light = light * (.30 + .45 * r ** 5)
            # Shade is warm, not grey.
            c = base * np.stack([light ** .82, light, light ** 1.28], -1) + 255 * .20 * spec[..., None] * (0 if skin else 1) + np.array([255, 170, 80]) * .13 * rim[..., None]
            # The pinch lies in its own shadow.
            c *= (1 - .55 * np.exp(-(r / .17) ** 2))[..., None]
            ok = np.ones_like(r, bool)
            if part: jag = .035 * np.sin(r * 31) + .05 * (noise(r, r * 0, 9) - .5) * 2; ok = (a * part > jag + .015)
            pts.append(p[ok]); cols.append(c[ok])
            if part and skin == 0:          # the pale broken edge
                jag = .035 * np.sin(r * 31) + .05 * (noise(r, r * 0, 9) - .5) * 2; e = ok & (a * part < jag + .035); 
                for d in np.linspace(0, .035, 9):
                    q = sheet(side, r[e], a[e], d)
                    for ax, g in view: q = turn(q, ax, g)
                    pts.append(q); cols.append(np.tile(np.array([250, 218, 152.]), (e.sum(), 1)) * (.86 + .14 * noise(r[e], a[e], 40))[:, None])
    p = np.concatenate(pts); c = np.concatenate(cols); u = ((p[:, 0] * zoom + shift[0]) * .5 + .5) * M; v = (.5 - (p[:, 1] * zoom + shift[1]) * .5) * M
    i = np.clip(u.astype(int), 0, M - 1); j = np.clip(v.astype(int), 0, M - 1); k = np.argsort(p[:, 2], kind="stable"); img = np.zeros((M, M, 4)); idx = j[k] * M + i[k]; flat = img.reshape(-1, 4); flat[idx, :3] = c[k]; flat[idx, 3] = 255
    # Close pinholes, then blend down.
    for _ in range(2):
        hole = img[..., 3] == 0; near = sum(np.roll(img, d, (0, 1)) for d in ((1, 0), (-1, 0), (0, 1), (0, -1))); cnt = near[..., 3] / 255; fill = hole & (cnt >= 3); img[fill, :3] = near[fill, :3] / cnt[fill, None]; img[fill, 3] = 255
    img[..., :3] *= img[..., 3:] / 255
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBa").resize((size, size), Image.LANCZOS).convert("RGBA"); im.save(f"{out}/{name}.png", optimize=True)
jobs = [("whole", [("x", -38), ("y", 16), ("z", -6)], None, 460, .92, (0, .10)), ("left", [("x", -34), ("y", 34), ("z", 12)], -1, 460, 1.1, (.42, .10)), ("right", [("x", -34), ("y", -30), ("z", -10)], 1, 460, 1.1, (-.42, .10))]
if __name__ == "__main__":
    from multiprocessing import get_context
    with get_context("fork").Pool(3) as pool: pool.starmap(render, jobs)
    # Only as much picture as there is cookie.
    for n, *_ in jobs: im = Image.open(f"{out}/{n}.png"); im.crop(im.getbbox()).save(f"{out}/{n}.png", optimize=True)
