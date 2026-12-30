"""Draws the Likhavat logo and writes every icon size from one definition.

The mark is the Devanagari letter "la", the first letter of Likhavat
(handwriting), hanging from a coral headline. Run: python store/make_icons.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
INDIGO, VIOLET, CORAL, WHITE = "#4338CA", "#7C3AED", "#FF7A59", "#FFFFFF"

# On Android's 108 unit icon grid: colour, start point, cubic curves.
STROKES = [
    (WHITE, (71, 38), [((71, 38), (71, 60), (71, 78))]),
    (WHITE, (71, 58), [
        ((67, 49), (54, 48), (53, 63)),
        ((52, 48), (35, 48), (35, 61)),
        ((35, 69), (41, 73), (46, 78)),
    ]),
    (CORAL, (29, 37), [((45, 34), (62, 39), (81, 35))]),
]
WIDTH = 7


def rgb(color):
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def draw_mark(image, scale, left=0.0, top=0.0):
    draw = ImageDraw.Draw(image)
    r = WIDTH / 2 * scale
    for color, start, curves in STROKES:
        p0 = start
        for p1, p2, p3 in curves:
            for i in range(601):
                t = i / 600
                x, y = (
                    (1 - t) ** 3 * p0[k] + 3 * (1 - t) ** 2 * t * p1[k]
                    + 3 * (1 - t) * t * t * p2[k] + t ** 3 * p3[k]
                    for k in (0, 1)
                )
                x, y = left + x * scale, top + y * scale
                draw.ellipse((x - r, y - r, x + r, y + r), fill=color)
            p0 = p3


def gradient(width, height):
    a, b = rgb(INDIGO), rgb(VIOLET)
    small = Image.new("RGB", (64, 64))
    small.putdata([
        tuple(round(a[k] + (b[k] - a[k]) * (x + y) / 126) for k in range(3))
        for y in range(64) for x in range(64)
    ])
    return small.resize((width, height), Image.Resampling.BICUBIC)


def icon(size, rounded):
    big = size * 4
    # Launchers show the middle 72 of 108 units.
    scale = big / 72
    image = gradient(big, big)
    draw_mark(image, scale, -18 * scale, -18 * scale)
    image = image.resize((size, size), Image.Resampling.LANCZOS)
    if not rounded:
        return image
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big, big), big * 0.22, fill=255)
    image.putalpha(mask.resize((size, size), Image.Resampling.LANCZOS))
    return image


def vector(monochrome):
    paths = "\n".join(
        f'    <path android:strokeColor="{WHITE if monochrome else color}"'
        f' android:strokeWidth="{WIDTH}" android:strokeLineCap="round"'
        f' android:strokeLineJoin="round"\n        android:pathData="M{x},{y} '
        + " ".join("C" + " ".join(f"{a},{b}" for a, b in c) for c in curves)
        + '"/>'
        for color, (x, y), curves in STROKES
    )
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp" android:height="108dp"\n'
        '    android:viewportWidth="108" android:viewportHeight="108">\n'
        f"{paths}\n</vector>\n"
    )


def main():
    for name, size in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
        icon(size, True).save(RES / f"mipmap-{name}/ic_launcher.png")
    (RES / "drawable/ic_launcher_foreground.xml").write_text(vector(False), "utf-8")
    (RES / "drawable/ic_launcher_monochrome.xml").write_text(vector(True), "utf-8")
    icon(512, False).save(ROOT / "store/icon-512.png")

    banner = gradient(1024 * 2, 500 * 2)
    draw_mark(banner, 6.6, 60, 120)
    draw = ImageDraw.Draw(banner)
    font = Path(__file__).parent / "Roboto-Medium.ttf"
    draw.text((800, 330), "Likhavat", WHITE, ImageFont.truetype(font, 230))
    draw.text((812, 620), "Write by hand. No ads.", "#E0E7FF", ImageFont.truetype(font, 82))
    banner.resize((1024, 500), Image.Resampling.LANCZOS).save(
        ROOT / "store/feature-graphic.png"
    )


main()
