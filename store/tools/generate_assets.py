"""Builds every Google Play graphic into ../graphics. Run: python3 generate_assets.py"""
import os
from PIL import Image, ImageDraw
from assets_common import *
from screens import SCREENS

OUT = os.path.join(os.path.dirname(__file__), "..", "graphics")
SHOTS = os.path.join(OUT, "screenshots")
os.makedirs(SHOTS, exist_ok=True)
ASSETS = os.path.join(os.path.dirname(__file__), "..", "..", "apps", "mobile", "assets")
os.makedirs(ASSETS, exist_ok=True)

# Icons and logo
icon = make_icon(1024)
icon.resize((512, 512), Image.LANCZOS).convert("RGB").save(f"{OUT}/icon_512.png")
make_icon(1024, rounded=True).save(f"{OUT}/logo_1024_rounded.png")
fg = make_icon(1024, transparent_fg=True)
fg.save(f"{OUT}/icon_adaptive_foreground_1024.png")
icon.save(f"{ASSETS}/icon.png")
fg.save(f"{ASSETS}/icon_foreground.png")

# Feature graphic (1024x500, required) and promo banner
wide_graphic(1024, 500, ["Your family's health,", "all in one app"]).save(f"{OUT}/feature_graphic_1024x500.png")
wide_graphic(1920, 1080, ["Find doctors nearby, book visits,", "and keep your family's health together"]).save(f"{OUT}/promo_banner_1920x1080.png")

# Phone screenshots 1080x1920 (Play: 16:9 to 9:16, min 320px, max 3840px)
for name, headline, sub, draw_screen in SCREENS:
    img = soft_circles(gradient(1080, 1920, BLUE, TEAL), [(980, 120, 300, 30), (60, 1000, 260, 18)])
    d = ImageDraw.Draw(img)
    for i, line in enumerate(headline.split("\n")):
        text(d, (540, 130 + i * 92), line, 78, (255, 255, 255), True, "mm")
    text(d, (540, 330), sub, 32, (225, 245, 250), anchor="mm")
    rrect(d, (100, 400, 980, 2100), 70, (12, 25, 36))        # phone body (bleeds off the bottom)
    rrect(d, (122, 422, 958, 2100), 52, BG)                  # screen
    d.rounded_rectangle((440, 440, 640, 470), 15, fill=(12, 25, 36))  # camera pill
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((122, 422, 958, 2100), 52, fill=255)
    layer = Image.new("RGB", img.size, BG)
    draw_screen(ImageDraw.Draw(layer), 122, 440, 836)
    img.paste(layer, (0, 0), mask)
    img.save(f"{SHOTS}/{name}.png")
print("done:", sorted(os.listdir(OUT)), sorted(os.listdir(SHOTS)))
