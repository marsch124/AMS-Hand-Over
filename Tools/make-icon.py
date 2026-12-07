#!/usr/bin/env python3
"""Draws the AMS Hand Over app icon: flat deep-green square, white hand-drawn pen going down into a tray.
24-point grid, one stroke weight, round line ends, no fill. 1024 RGB, fully opaque (no alpha).
Writes the asset catalogs of both apps."""
import math, os, json, random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 4
S = 1024 * SS
BLUE = (round(0.04 * 255), round(0.45 * 255), round(0.24 * 255))  # deep green
WHITE = (255, 255, 255)

def pen_pts():
    tip=(9.0,16.5); end=(18.2,3.2)
    dx,dy=end[0]-tip[0],end[1]-tip[1]; L=math.hypot(dx,dy); ux,uy=dx/L,dy/L; nx,ny=-uy,ux
    h=2.1; sh=5.0
    at=lambda t,o:(tip[0]+ux*t+nx*o, tip[1]+uy*t+ny*o)
    return tip,at(sh,-h),at(L,-h),at(L,h),at(sh,h)

def pen(line):
    tip,a,b,c,d=pen_pts()
    for p,q in ((tip,a),(a,b),(b,c),(c,d),(d,tip)): line(p,q)

def render(stroke, bg=BLUE, mode='RGB', scale_px=560, only=None):
    random.seed(11)
    FG = WHITE if mode == 'RGB' else (0, 0, 0, 255)
    img = Image.new(mode, (S, S), bg)
    d = ImageDraw.Draw(img)
    scale = scale_px * SS / 24
    ox, oy = S / 2 - 12.0 * scale, S / 2 - 12.0 * scale
    P = lambda x, y: (ox + x * scale, oy + y * scale)
    r = stroke * scale / 2
    step = 1.5 * SS

    part = {'now': None}
    def dab(pt):
        if only and part['now'] != only: return
        d.ellipse([pt[0] - r, pt[1] - r, pt[0] + r, pt[1] + r], fill=FG)

    def line(a, b):
        (ax, ay), (bx, by) = P(*a), P(*b)
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        nx, ny = -(by - ay), (bx - ax)
        ln = math.hypot(nx, ny) or 1
        amp = 0.05 * scale * random.choice((-1, 1))
        for i in range(n + 1):
            t = i / n
            w = amp * math.sin(math.pi * t)
            dab((ax + (bx - ax) * t + nx / ln * w, ay + (by - ay) * t + ny / ln * w))

    def arc(cx_, cy_, rad, a0, a1):
        c = P(cx_, cy_); R = rad * scale
        n = max(1, int(abs(a1 - a0) * math.pi / 180 * R / step))
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            dab((c[0] + R * math.cos(a), c[1] + R * math.sin(a)))

    part['now'] = 'pen'; pen(line)                 # the pen, nib down into the tray
    part['now'] = 'tray'
    line((3.5, 14.5), (3.5, 19.0)); arc(6.0, 19.0, 2.5, 180, 90)   # the tray: low sides, round bottom corners
    line((6.0, 21.5), (18.0, 21.5))
    arc(18.0, 19.0, 2.5, 90, 0); line((20.5, 19.0), (20.5, 14.5))
    return img.resize((1024, 1024), Image.LANCZOS)

img = render(1.9)
heavy = render(2.9)

def catalog(path, images):
    os.makedirs(path, exist_ok=True)
    json.dump({"images": images, "info": {"version": 1, "author": "xcode"}}, open(os.path.join(path, "Contents.json"), "w"), indent=2)
    json.dump({"info": {"version": 1, "author": "xcode"}}, open(os.path.join(os.path.dirname(path), "Contents.json"), "w"), indent=2)

# iPhone: one 1024 icon
ios = os.path.join(ROOT, "iOS", "Resources", "Assets.xcassets", "AppIcon.appiconset")
catalog(ios, [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}])
img.save(os.path.join(ios, "icon-1024.png"))

# Mac: all sizes
mac = os.path.join(ROOT, "Mac", "Resources", "Assets.xcassets", "AppIcon.appiconset")
entries = []
os.makedirs(mac, exist_ok=True)
for base in (16, 32, 128, 256, 512):
    for mult, suffix in ((1, ""), (2, "@2x")):
        px = base * mult
        fn = f"icon_{base}x{base}{suffix}.png"
        (heavy if px <= 64 else img).resize((px, px), Image.LANCZOS).save(os.path.join(mac, fn))
        entries.append({"filename": fn, "idiom": "mac", "scale": f"{mult}x", "size": f"{base}x{base}"})
catalog(mac, entries)
os.makedirs(os.path.join(ROOT, "Docs"), exist_ok=True)
img.save(os.path.join(ROOT, "Docs", "icon-1024.png"))
print("ok")

# Mac menu bar symbol: same tray + pen, black on clear, used as a template image
mb = os.path.join(ROOT, "Mac", "Resources", "Assets.xcassets", "TrayPen.imageset")
os.makedirs(mb, exist_ok=True)
big = render(2.6, (0, 0, 0, 0), 'RGBA', 880)
crop = big.crop((72, 72, 952, 952))
for px, suffix, mult in ((18, "", "1x"), (36, "@2x", "2x"), (54, "@3x", "3x")):
    crop.resize((px, px), Image.LANCZOS).save(os.path.join(mb, f"traypen{suffix}.png"))
json.dump({"images": [{"filename": f"traypen{sf}.png", "idiom": "universal", "scale": m} for sf, m in (("", "1x"), ("@2x", "2x"), ("@3x", "3x"))],
           "info": {"version": 1, "author": "xcode"}, "properties": {"template-rendering-intent": "template"}},
          open(os.path.join(mb, "Contents.json"), "w"), indent=2)

# Mac menu bar: the tray alone, painted green on top of the sign when something arrives (0.13: the pen keeps its colour)
tb = os.path.join(ROOT, "Mac", "Resources", "Assets.xcassets", "Tray.imageset")
os.makedirs(tb, exist_ok=True)
tray = render(2.6, (0, 0, 0, 0), 'RGBA', 880, only='tray').crop((72, 72, 952, 952))
for px, suffix, mult in ((18, "", "1x"), (36, "@2x", "2x"), (54, "@3x", "3x")):
    tray.resize((px, px), Image.LANCZOS).save(os.path.join(tb, f"tray{suffix}.png"))
json.dump({"images": [{"filename": f"tray{sf}.png", "idiom": "universal", "scale": m} for sf, m in (("", "1x"), ("@2x", "2x"), ("@3x", "3x"))],
           "info": {"version": 1, "author": "xcode"}, "properties": {"template-rendering-intent": "template"}},
          open(os.path.join(tb, "Contents.json"), "w"), indent=2)
