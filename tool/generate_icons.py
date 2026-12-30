"""Generate NIVO launcher, web and in-app icons. Run from anywhere: python3 tool/generate_icons.py"""
import math
import os

from PIL import Image, ImageDraw

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG = (10, 16, 32, 255)
CYAN = (56, 225, 255, 255)
WHITE = (255, 255, 255, 255)
S = 2048


def mark(scale):
    """Ring-and-N mark on a transparent canvas; scale is the share of the canvas."""
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    k = S * scale / 200

    def pt(x, y):
        return (S / 2 + (x - 100) * k, S / 2 + (y - 100) * k)

    def stroke(points, width, color):
        r = width * k / 2
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            steps = int(math.hypot(x2 - x1, y2 - y1) * k / 2) + 1
            for i in range(steps + 1):
                x, y = pt(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps)
                d.ellipse((x - r, y - r, x + r, y + r), fill=color)

    ring = [(100 + 88 * math.cos(math.radians(a)), 100 + 88 * math.sin(math.radians(a)))
            for a in range(-78, 238, 2)]
    stroke(ring, 9, CYAN)
    stroke([(66, 138), (66, 64), (134, 136), (134, 62)], 17, WHITE)
    stroke([(82, 19), (82, 19)], 18, CYAN)
    return img


def save(img, path, size):
    path = os.path.join(BASE, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path)


def on_bg(scale):
    img = Image.new('RGBA', (S, S), BG)
    img.alpha_composite(mark(scale))
    return img


res = 'android/app/src/main/res'
for den, fg, legacy in [('mdpi', 108, 48), ('hdpi', 162, 72), ('xhdpi', 216, 96),
                        ('xxhdpi', 324, 144), ('xxxhdpi', 432, 192)]:
    # adaptive icon: keep the mark inside the central safe zone
    save(mark(0.56), f'{res}/mipmap-{den}/ic_launcher_foreground.png', fg)
    save(Image.new('RGBA', (S, S), BG), f'{res}/mipmap-{den}/ic_launcher_background.png', fg)
    save(on_bg(0.76), f'{res}/mipmap-{den}/ic_launcher.png', legacy)

save(on_bg(0.8), 'assets/icon/nivo_logo.png', 512)
save(on_bg(0.8), 'web/favicon.png', 32)
for size in (192, 512):
    save(on_bg(0.8), f'web/icons/Icon-{size}.png', size)
    save(on_bg(0.62), f'web/icons/Icon-maskable-{size}.png', size)
