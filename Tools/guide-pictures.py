#!/usr/bin/env python3
"""Guide pictures for How it works: cut parts out of real screenshots (day + night) into image sets.

  python3 Tools/guide-pictures.py ios <folder with main|mark|settings-light|dark.png>
  python3 Tools/guide-pictures.py mac <folder with menu-Light|Dark.png and settings-Light|Dark.png>

The screenshots come from DEBUG launch arguments with invented things only (iOS: -hoDemo, -hoDemoMark -hoDemoSelect,
-hoDemoSettings on an own simulator; Mac: -hoGuideMenu / -hoGuideSettings on a test copy). Each set holds the day picture
and the night picture as its dark appearance, so the app follows the device's look with no code. 256 colours keep them small.
"""
import json, os, sys
from PIL import Image

# name: (source, top px, bottom px)   (full width)
IOS = {
    "guide-send": ("main", 200, 830),
    "guide-shots": ("main", 900, 1545),
    "guide-frommac": ("main", 1580, 2150),
    "guide-sent": ("main", 2230, 2622),
    "guide-mark": ("mark", 180, 2500),
    "guide-settings": ("settings", 200, 1760),
}
MAC = {
    "guide-menu": ("menu", 0, 1438),
    "guide-menu-received": ("menu", 590, 1060),
    "guide-menu-send": ("menu", 1060, 1320),
    "guide-mac-settings": ("settings", 225, 720, 322),   # right of the sidebar, below the folder line
}

def write(folder, name, day, night):
    d = os.path.join(folder, name + ".imageset"); os.makedirs(d, exist_ok=True)
    for im, f in ((day, "day.png"), (night, "night.png")):
        im.convert("RGB").quantize(256, method=Image.Quantize.MEDIANCUT).save(os.path.join(d, f), optimize=True)
    json.dump({"images": [{"idiom": "universal", "filename": "day.png"},
                          {"idiom": "universal", "filename": "night.png", "appearances": [{"appearance": "luminosity", "value": "dark"}]}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)

def main():
    kind, src = sys.argv[1], sys.argv[2]
    root = os.path.join(os.path.dirname(__file__), "..")
    if kind == "ios":
        table, out, looks, scale = IOS, os.path.join(root, "iOS/Resources/Assets.xcassets"), ("light", "dark"), 2 / 3
    else:
        table, out, looks, scale = MAC, os.path.join(root, "Mac/Resources/Assets.xcassets"), ("Light", "Dark"), 1
    for name, (base, top, bottom, *left) in table.items():
        pics = []
        for look in looks:
            im = Image.open(os.path.join(src, f"{base}-{look}.png"))
            im = im.crop((left[0] if left else 0, top, im.width, min(bottom, im.height)))
            if scale != 1: im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
            pics.append(im)
        write(out, name, *pics)
        print(name, pics[0].size)

if __name__ == "__main__":
    main()
