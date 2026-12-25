#!/usr/bin/env python3
"""Generates crisp GT5 Nav Pro icons for Huawei Watch GT 5 (114x114 & 80x80) and iOS (1024x1024)."""
import os
import math
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def draw_icon(size: int, round_mask: bool = False) -> Image.Image:
    scale = 4
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Background circle or rounded square
    bg_dark = (8, 13, 20, 255)
    ring_cyan = (0, 229, 255, 255)
    if round_mask:
        d.ellipse((0, 0, s - 1, s - 1), fill=bg_dark)
        d.ellipse((s * 0.04, s * 0.04, s * 0.96, s * 0.96), outline=ring_cyan, width=max(2, int(s * 0.035)))
    else:
        r = int(s * 0.22)
        d.rounded_rectangle((0, 0, s - 1, s - 1), radius=r, fill=bg_dark)
        d.ellipse((s * 0.09, s * 0.09, s * 0.91, s * 0.91), outline=(30, 52, 77, 255), width=max(2, int(s * 0.025)))
        # Cyan route arc
        d.arc((s * 0.14, s * 0.14, s * 0.86, s * 0.86), start=205, end=335, fill=ring_cyan, width=max(3, int(s * 0.04)))

    # Subtle radar glow circles
    cx, cy = s / 2, s / 2
    for frac, alpha in [(0.34, 40), (0.24, 65)]:
        rr = s * frac
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), outline=(0, 229, 255, alpha), width=max(1, int(s * 0.01)))

    # Neon green navigation arrow pointing up-right slightly
    tip = (cx, cy - s * 0.28)
    right = (cx + s * 0.22, cy + s * 0.22)
    notch = (cx, cy + s * 0.10)
    left = (cx - s * 0.22, cy + s * 0.22)
    # Shadow halo
    halo_r = s * 0.26
    d.ellipse((cx - halo_r, cy - halo_r + s * 0.02, cx + halo_r, cy + halo_r + s * 0.02), fill=(0, 229, 255, 50))

    d.polygon([tip, right, notch, left], fill=(0, 255, 136, 255), outline=(255, 255, 255, 255))
    # Crisp thicker outline
    d.line([tip, right, notch, left, tip], fill=(255, 255, 255, 255), width=max(2, int(s * 0.022)), joint="curve")

    # Tiny red speed-dot accent at bottom right
    dot_r = s * 0.075
    dx, dy = cx + s * 0.26, cy - s * 0.25
    d.ellipse((dx - dot_r, dy - dot_r, dx + dot_r, dy + dot_r), fill=(255, 59, 48, 255), outline=(8, 13, 20, 255), width=max(1, int(s * 0.015)))

    return img.resize((size, size), Image.Resampling.LANCZOS)


def main():
    watch_media = os.path.join(ROOT, "watch-gt5", "entry", "src", "main", "resources", "base", "media")
    os.makedirs(watch_media, exist_ok=True)
    draw_icon(114, round_mask=True).save(os.path.join(watch_media, "icon.png"))
    draw_icon(80, round_mask=True).save(os.path.join(watch_media, "icon_small.png"))

    ios_icon_dir = os.path.join(ROOT, "ios-companion", "GT5NavApp", "Assets.xcassets", "AppIcon.appiconset")
    os.makedirs(ios_icon_dir, exist_ok=True)
    draw_icon(1024, round_mask=False).save(os.path.join(ios_icon_dir, "AppIcon.png"))

    with open(os.path.join(ios_icon_dir, "Contents.json"), "w", encoding="utf-8") as f:
        f.write('''{
  "images": [
    {
      "filename": "AppIcon.png",
      "idiom": "universal",
      "platform": "ios",
      "size": "1024x1024"
    }
  ],
  "info": {
    "author": "xcode",
    "version": 1
  }
}
''')
    assets_root = os.path.join(ROOT, "ios-companion", "GT5NavApp", "Assets.xcassets")
    with open(os.path.join(assets_root, "Contents.json"), "w", encoding="utf-8") as f:
        f.write('{\n  "info": {\n    "author": "xcode",\n    "version": 1\n  }\n}\n')
    print("Generated icons: 114x114, 80x80 (Watch GT 5) and 1024x1024 (iOS AppIcon)")


if __name__ == "__main__":
    main()
