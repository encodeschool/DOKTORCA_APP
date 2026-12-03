"""Shared drawing helpers and brand colours for the Salomat store graphics.

Edit colours here and re-run `python3 generate_assets.py` to rebuild every image.
"""
import math
from PIL import Image, ImageDraw, ImageFont

BLUE, TEAL = (31, 122, 224), (20, 184, 166)
GREEN, WARN, RED = (22, 163, 74), (245, 158, 11), (220, 38, 38)
BG, CARD, TEXT, MUTED = (244, 249, 252), (255, 255, 255), (15, 42, 61), (93, 122, 140)
FONT_DIR = "/usr/share/fonts/truetype/dejavu/"


def font(size, bold=False):
    return ImageFont.truetype(FONT_DIR + ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"), size)


def gradient(w, h, c1, c2):
    """Diagonal gradient from c1 (top-left) to c2 (bottom-right)."""
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = (x / w + y / h) / 2
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return img


def text(d, xy, value, size, fill=TEXT, bold=False, anchor="la"):
    d.text(xy, value, font=font(size, bold), fill=fill, anchor=anchor)


def rrect(d, box, radius, fill, outline=None, width=1):
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def heart_points(cx, cy, size):
    """Classic parametric heart curve, scaled to roughly `size` pixels wide."""
    pts = []
    for i in range(0, 360, 2):
        t = math.radians(i)
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * size / 34, cy - y * size / 34))
    return pts


def draw_mark(d, cx, cy, size, heart=(255, 255, 255), plus=TEAL):
    """The Salomat mark: a heart with a medical cross inside."""
    d.polygon(heart_points(cx, cy, size), fill=heart)
    arm, thick = size * 0.17, size * 0.085
    d.rounded_rectangle((cx - arm, cy - thick - size * 0.03, cx + arm, cy + thick - size * 0.03), thick, fill=plus)
    d.rounded_rectangle((cx - thick, cy - arm - size * 0.03, cx + thick, cy + arm - size * 0.03), thick, fill=plus)


def make_icon(size, rounded=False, transparent_fg=False):
    """Draw at 4x then downscale for smooth edges."""
    s = size * 4
    if transparent_fg:  # adaptive-icon foreground: mark only, inside the safe zone
        img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        draw_mark(ImageDraw.Draw(img), s / 2, s / 2, s * 0.46)
    else:
        img = gradient(s, s, BLUE, TEAL).convert("RGBA")
        draw_mark(ImageDraw.Draw(img), s / 2, s / 2, s * 0.58)
        if rounded:
            mask = Image.new("L", (s, s), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, s, s), s * 0.22, fill=255)
            img.putalpha(mask)
    return img.resize((size, size), Image.LANCZOS)


def soft_circles(img, specs):
    """Decorative translucent circles: [(x, y, radius, alpha)]."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for x, y, r, a in specs:
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, a))
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def wide_graphic(w, h, tagline_lines):
    """Used for the Play feature graphic (1024x500) and the large promo banner."""
    k = w / 1024
    img = soft_circles(gradient(w, h, BLUE, TEAL), [(w * 0.9, h * 0.1, 260 * k, 28), (w * 0.75, h * 1.0, 220 * k, 22)])
    img.paste(make_icon(int(260 * k), rounded=True), (int(70 * k), int(h / 2 - 130 * k)),
              make_icon(int(260 * k), rounded=True))
    d = ImageDraw.Draw(img)
    x = int(380 * k)
    text(d, (x, int(h / 2 - 120 * k)), "Salomat", int(104 * k), (255, 255, 255), True)
    for i, line in enumerate(tagline_lines):
        text(d, (x + 4, int(h / 2 + 10 * k + i * 44 * k)), line, int(34 * k), (225, 245, 250))
    return img
