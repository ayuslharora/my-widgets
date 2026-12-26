"""Joins numbered pictures into one looping WebP. The last 8 fade into the first 8, so the loop has no jump."""
import glob, sys
from PIL import Image, ImageDraw
frames = [Image.open(f).convert("RGBA") for f in sorted(glob.glob(sys.argv[1] + "/*.png"))]
# A film has square corners. Round them like the drawn ones.
if frames[0].getpixel((0, 0))[3] == 255:
    w, h = frames[0].size; mask = Image.new("L", (w * 4, h * 4)); ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), h * 4 * 24 // 164, fill=255); mask = mask.resize((w, h), Image.LANCZOS)
    for f in frames: f.putalpha(mask)
fade = 8; n = len(frames) - fade
loop = [Image.blend(frames[n + i], frames[i], (i + 0.5) / fade) if i < fade else frames[i] for i in range(n)]
loop[0].save(sys.argv[2], save_all=True, append_images=loop[1:], duration=1000 // 12, loop=0, quality=72, method=3)
