"""Draws the Codex mascot in pixels: 16 frames for Resources/robot. Usage: python3 scripts/robot.py Resources/robot"""
import os, sys
from PIL import Image
W, H = 110, 60
BODY, TOP, EDGE, SCREEN, RIM, GLOW, WARM = (92, 124, 240), (130, 158, 255), (62, 88, 196), (22, 28, 74), (48, 66, 158), (168, 238, 255), (255, 190, 92)
os.makedirs(sys.argv[1], exist_ok=True)
for i in range(16):
    im = Image.new("RGBA", (W, H)); px = im.load()
    def box(x, y, w, h, c):
        for a in range(x, x + w):
            for b in range(y, y + h):
                if 0 <= a < W and 0 <= b < H: px[a, b] = c + (255,)
    def ball(cx, cy, r, c, tall=1.0):
        for a in range(int(cx - r) - 1, int(cx + r) + 2):
            for b in range(int(cy - r * tall) - 1, int(cy + r * tall) + 2):
                if (a + .5 - cx) ** 2 + ((b + .5 - cy) / tall) ** 2 <= r * r: box(a, b, 1, 1, c)
    beat = i % 4; up = 2 if beat in (1, 2) else 0; sway = -1 if i // 4 % 2 else 1; x = 48 + sway; y = 23 - up
    # legs stay on the ground, arms swing in turn
    box(40, 50, 6, 9, EDGE); box(50, 50, 6, 9, EDGE); box(40, 50, 5, 8, BODY); box(50, 50, 5, 8, BODY)
    wave = 6 if i // 4 % 2 else 0
    ball(33, 46 - up - wave, 4, EDGE, 1.3); ball(63, 46 - up - (6 - wave), 4, EDGE, 1.3)
    ball(33, 45 - up - wave, 3.4, BODY, 1.3); ball(63, 45 - up - (6 - wave), 3.4, BODY, 1.3)
    ball(48, 47 - up / 2, 11.5, EDGE, .78); ball(48, 46 - up / 2, 11, BODY, .78)
    # the cloud: a dark one, then a lit one a little higher
    puffs = [(-13, -2, 9), (13, -2, 9), (-7, -10, 9), (6, -11, 9.5), (-11, 7, 9.5), (11, 7, 9.5), (0, 0, 15)]
    for dy, c in ((1, EDGE), (0, BODY)):
        for a, b, r in puffs: ball(x + a, y + b + dy, r, c)
    ball(x - 8, y - 14, 3.5, TOP, .6); ball(x + 5, y - 16, 4, TOP, .5)
    # the screen, with a cursor that blinks
    box(x - 15, y - 5, 30, 18, RIM); box(x - 16, y - 3, 32, 14, RIM); box(x - 14, y - 4, 28, 16, SCREEN); box(x - 15, y - 2, 30, 12, SCREEN)
    for k in range(4): box(x - 10 + k, y + k, 2, 2, GLOW); box(x - 10 + k, y + 7 - k, 2, 2, GLOW)
    if i % 8 < 5: box(x + 2, y + 7, 8, 2, GLOW)
    for k in range(2): box(43 + k, 44 - up // 2 + k, 1, 1, GLOW); box(43 + k, 47 - up // 2 - k, 1, 1, GLOW)
    box(47, 48 - up // 2, 5, 1, GLOW)
    # lines of code float up beside him
    for k, (n, c) in enumerate([(14, TOP), (8, GLOW), (12, WARM)]):
        at = 48 - (i * 2 + k * 11) % 32
        box(82, at, n, 2, c)
    im.save(f"{sys.argv[1]}/idle-{i + 1}.png")
