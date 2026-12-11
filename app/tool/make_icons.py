"""Draws the Yalla Netla3 app icon (dotted path from home to a rose pin on indigo)
into the Android and web icon files that CI copies over `flutter create`'s defaults.

Run from app/:  python3 tool/make_icons.py      (needs Pillow)
iOS draws the same mark on the Mac with tool/make_icon.swift (see setup_ios.sh).
"""
from pathlib import Path

from PIL import Image, ImageDraw

INDIGO = (0x2D, 0x2A, 0x6E)
ROSE = (0xB5, 0x61, 0x7E)
WHITE = (0xFF, 0xFF, 0xFF)
OUT = Path(__file__).parent / "icons"


def cubic(p0, p1, p2, p3, n=200):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        pts.append((u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                    u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]))
    return pts


def mark(size, scale, background=True):
    """The mark in a 100-unit box, drawn at `scale` of the canvas, 4x supersampled."""
    ss = 4
    big = size * ss
    img = Image.new("RGBA", (big, big), INDIGO + (255,) if background else (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    k = big * scale / 100
    off = (big - 100 * k) / 2

    def p(x, y):
        return (off + x * k, off + y * k)

    trail = cubic((16, 86), (34, 86), (30, 64), (48, 62)) + cubic((48, 62), (66, 60), (70, 54), (66, 42))[1:]
    # Round dots every 8 units of arc length.
    acc, nxt = 0.0, 8.0
    for (x0, y0), (x1, y1) in zip(trail, trail[1:]):
        seg = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        while acc + seg >= nxt and nxt < 999:
            t = (nxt - acc) / seg
            cx, cy = p(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
            r = 2.5 * k
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=WHITE if background else INDIGO)
            nxt += 8
        acc += seg
    # Home ring.
    cx, cy = p(16, 86)
    r = 5.2 * k
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=WHITE if background else INDIGO, width=round(3.8 * k))
    # Pin with its hole.
    body = (cubic((66, 4), (56.6, 4), (49, 11.3), (49, 20.3)) + cubic((49, 20.3), (49, 30.9), (60.4, 39), (64.6, 42.7))
            + [(66, 43.8)] + cubic((67.4, 42.7), (71.6, 39), (83, 30.9), (83, 20.3)) + cubic((83, 20.3), (83, 11.3), (75.4, 4), (66, 4)))
    d.polygon([p(x, y) for x, y in body], fill=ROSE)
    cx, cy = p(66, 20)
    r = 6.2 * k
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=INDIGO + (255,) if background else (0, 0, 0, 0))
    return img.resize((size, size), Image.LANCZOS)


def save(img, rel):
    path = OUT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    print("wrote", path)


if __name__ == "__main__":
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        save(mark(px, 0.74).convert("RGB"), f"android/mipmap-{folder}/ic_launcher.png")
    for px in (192, 512):
        save(mark(px, 0.74).convert("RGB"), f"web/icons/Icon-{px}.png")
        save(mark(px, 0.6).convert("RGB"), f"web/icons/Icon-maskable-{px}.png")
    save(mark(32, 0.8).convert("RGB"), "web/favicon.png")
    save(mark(1024, 0.74).convert("RGB"), "icon-1024.png")
