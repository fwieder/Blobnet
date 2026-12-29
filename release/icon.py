# Draws the app icons: the glowing core with three blobs. python3 release/icon.py
import math, os
from PIL import Image, ImageDraw, ImageFilter
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
S = 2048
im = Image.new("RGB", (S, S), (14, 19, 26)); d = ImageDraw.Draw(im)
for i in range(1, 8): d.line([(i*256, 0), (i*256, S)], fill=(22, 30, 39), width=5); d.line([(0, i*256), (S, i*256)], fill=(22, 30, 39), width=5)
def glow(x, y, r, c, a):
    global im, d
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).ellipse([x-r, y-r, x+r, y+r], fill=a)
    im = Image.composite(Image.new("RGB", (S, S), c), im, m.filter(ImageFilter.GaussianBlur(r*.35))); d = ImageDraw.Draw(im)
def disc(x, y, r, c): d.ellipse([x-r, y-r, x+r, y+r], fill=c)
C = (1024, 1080); blobs = [(480, 560, 190, (122, 224, 84)), (1600, 640, 170, (84, 188, 255)), (1290, 1690, 160, (255, 138, 72))]
for x, y, r, c in blobs:
    d.line([C, (x, y)], fill=(71, 105, 125), width=92)
    dx, dy = C[0]-x, C[1]-y; l = math.hypot(dx, dy); k = r + 75
    while k < l-400: disc(x+dx*k/l, y+dy*k/l, 30, c); k += 105
for x, y, r, c in blobs:
    glow(x, y, r*1.5, c, 90); disc(x, y, r, tuple(int(v*.55) for v in c)); disc(x, y, int(r*.8), c); disc(x-r*.25, y-r*.28, int(r*.2), tuple(min(255, int(v+(255-v)*.6)) for v in c))
glow(*C, 520, (255, 206, 80), 130); disc(*C, 345, (143, 106, 20)); disc(*C, 300, (255, 214, 92)); disc(C[0]-95, C[1]-105, 66, (255, 243, 200))
# iOS rounds the corners itself, everything important stays inside the maskable safe zone
for n in (180, 192, 512): im.resize((n, n), Image.LANCZOS).save(f"web/icon-{n}.png", optimize=True)
a = Image.new("L", (S, S), 0); ImageDraw.Draw(a).rounded_rectangle([200, 200, 1848, 1848], 370, fill=255)
o = Image.new("RGB", (S, S)); o.paste(im.resize((1648, 1648), Image.LANCZOS), (200, 200)); o.putalpha(a)
o.resize((512, 512), Image.LANCZOS).save("icon.png", optimize=True)
