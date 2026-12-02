#!/usr/bin/env python3
"""Erzeugt das App-Icon von Sprachduett als Vektor (SVG) und als PNG in allen Größen.

Motiv: zwei Sprechblasen (Creme und Sonnengold), deren Rundungen und Schwänze
gemeinsam ein Herz bilden, vor einem Sonnenuntergangs-Verlauf (Koralle → Tiefblau).

Ausgabe:
  design/AppIcon.svg                                       Vektorquelle
  Sprachduett/Resources/Assets.xcassets/AppIcon.appiconset Universal 1024 (hell, dunkel, getönt)
  design/icon-sizes/                                       Alle klassischen iOS-Größen (für Store/Marketing)
"""
import json
import math
import pathlib

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[1]
ICONSET = ROOT / "Sprachduett/Resources/Assets.xcassets/AppIcon.appiconset"
DESIGN = ROOT / "design"
S = 1024

CORAL = (242, 101, 79)
SUNSET = (255, 177, 61)
DEEP = (30, 45, 85)
CREAM = (255, 245, 236)
GOLD = (255, 190, 80)


def geometry(scale=1.0):
    """Herz aus zwei Kreisen + Schwänzen. Gibt Kreise und Schwanz-Polygone zurück."""
    cx, cy = 512 * scale, 470 * scale
    r = 205 * scale
    d = 150 * scale
    tip = (cx, cy + 365 * scale)
    shapes = []
    for side in (-1, 1):
        c = (cx + side * d, cy)
        # äußerer Tangentenpunkt vom Herz-Spitzenpunkt an den Kreis
        dx, dy = tip[0] - c[0], tip[1] - c[1]
        dist = math.hypot(dx, dy)
        base = math.atan2(dy, dx)
        off = math.acos(r / dist)
        ang = base - side * off  # Außenseite
        tangent = (c[0] + r * math.cos(ang), c[1] + r * math.sin(ang))
        inner = (cx + side * 8 * scale, cy + 40 * scale)
        shapes.append({"center": c, "r": r, "tail": [tangent, tip, inner]})
    return shapes


def gradient(size, top, bottom):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        t = y / (size - 1)
        t = t * t * (3 - 2 * t)
        col = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(size):
            px[x, y] = col
    return img


def bubble_mask(shape, k):
    m = Image.new("L", (S * k, S * k), 0)
    dr = ImageDraw.Draw(m)
    (x, y), r = shape["center"], shape["r"]
    dr.ellipse([x - r, y - r, x + r, y + r], fill=255)
    dr.polygon(shape["tail"], fill=255)
    return m


def render(variant="light"):
    k = 4
    shapes = geometry(k)
    if variant == "dark":
        bg = gradient(S * k, (40, 30, 60), (10, 16, 34))
        left_col, right_col = CORAL, GOLD
    elif variant == "tinted":
        bg = Image.new("RGB", (S * k, S * k), (0, 0, 0))
        left_col, right_col = (235, 235, 235), (170, 170, 170)
    else:
        bg = gradient(S * k, CORAL, DEEP)
        # warmer Sonnenstreifen
        glow = Image.new("L", (S * k, S * k), 0)
        ImageDraw.Draw(glow).ellipse([-200 * k, -420 * k, 1224 * k, 520 * k], fill=110)
        glow = glow.filter(ImageFilter.GaussianBlur(90 * k))
        bg = Image.composite(Image.new("RGB", bg.size, SUNSET), bg, glow)
        left_col, right_col = CREAM, GOLD

    left, right = (bubble_mask(s, k) for s in shapes)
    # Schatten
    shadow = ImageChops.lighter(left, right).filter(ImageFilter.GaussianBlur(26 * k))
    shadow = shadow.point(lambda v: int(v * 0.35))
    shadow = ImageChops.offset(shadow, 0, 22 * k)
    bg = Image.composite(Image.new("RGB", bg.size, (10, 14, 30)), bg, shadow)

    bg = Image.composite(Image.new("RGB", bg.size, left_col), bg, left)
    # Spalt zwischen den Blasen: rechte Blase mit Hintergrundrand
    gap = right.filter(ImageFilter.MaxFilter(1 + 2 * (9 * k // 2)))
    edge = ImageChops.subtract(gap, right)
    edge = ImageChops.multiply(edge, left)
    bg = Image.composite(Image.new("RGB", bg.size, DEEP if variant != "tinted" else (0, 0, 0)), bg, edge)
    bg = Image.composite(Image.new("RGB", bg.size, right_col), bg, right)

    # zwei kleine Sprechpunkte je Blase
    dr = ImageDraw.Draw(bg)
    for s, col in ((shapes[0], (242, 101, 79) if variant != "tinted" else (90, 90, 90)),
                   (shapes[1], (255, 245, 236) if variant != "tinted" else (240, 240, 240))):
        (x, y) = s["center"]
        for i in (-1, 0, 1):
            rr = 22 * k
            px = x + i * 62 * k
            dr.ellipse([px - rr, y - 10 * k - rr, px + rr, y - 10 * k + rr], fill=col)
    return bg.resize((S, S), Image.LANCZOS)


def svg():
    shapes = geometry()
    parts = []
    for s, fill in zip(shapes, ("#FFF5EC", "#FFBE50")):
        (x, y), r = s["center"], s["r"]
        pts = " ".join(f"{px:.1f},{py:.1f}" for px, py in s["tail"])
        parts.append(f'<g fill="{fill}"><circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}"/><polygon points="{pts}"/></g>')
    dots = []
    for s, fill in zip(shapes, ("#F2654F", "#FFF5EC")):
        (x, y) = s["center"]
        for i in (-1, 0, 1):
            dots.append(f'<circle cx="{x + i * 62:.1f}" cy="{y - 10:.1f}" r="22" fill="{fill}"/>')
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <defs>
    <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#F2654F"/><stop offset="0.45" stop-color="#E8775A"/><stop offset="1" stop-color="#1E2D55"/>
    </linearGradient>
  </defs>
  <rect width="1024" height="1024" fill="url(#sky)"/>
  {parts[0]}
  <g stroke="#1E2D55" stroke-width="18">{parts[1]}</g>
  {parts[1]}
  {''.join(dots)}
</svg>
"""


def main():
    ICONSET.mkdir(parents=True, exist_ok=True)
    DESIGN.mkdir(exist_ok=True)
    (DESIGN / "AppIcon.svg").write_text(svg())
    light = render("light")
    light.save(ICONSET / "AppIcon.png")
    render("dark").save(ICONSET / "AppIcon-Dark.png")
    render("tinted").convert("L").save(ICONSET / "AppIcon-Tinted.png")
    contents = {
        "images": [
            {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "dark"}],
             "filename": "AppIcon-Dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "tinted"}],
             "filename": "AppIcon-Tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (ICONSET / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    sizes = DESIGN / "icon-sizes"
    sizes.mkdir(exist_ok=True)
    for pt, scales in [(20, (2, 3)), (29, (2, 3)), (40, (2, 3)), (60, (2, 3)), (76, (1, 2)), (83.5, (2,)), (1024, (1,))]:
        for sc in scales:
            px = int(round(pt * sc))
            name = f"AppIcon-{pt:g}@{sc}x.png" if pt != 1024 else "AppIcon-1024.png"
            light.resize((px, px), Image.LANCZOS).save(sizes / name)
    print("Icon erzeugt:", ICONSET)


if __name__ == "__main__":
    main()
