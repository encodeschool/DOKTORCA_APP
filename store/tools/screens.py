"""Phone UI mock-ups used inside the promo screenshots.

Each function draws one screen into the area starting at (ox, oy) with width W.
"""
import random
from PIL import ImageDraw
from assets_common import *

NAV_Y = 1790  # bottom navigation bar top edge (image coordinates)


def card(d, x, y, w, h, fill=CARD):
    rrect(d, (x, y, x + w, y + h), 28, fill)


def avatar(d, cx, cy, r, color=BLUE, label=""):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)
    if label:
        text(d, (cx, cy), label, int(r * 0.9), (255, 255, 255), True, "mm")


def pill(d, x, y, label, fill=BLUE, fg=(255, 255, 255), size=30, pad=26, h=60):
    w = int(font(size, True).getlength(label)) + pad * 2
    rrect(d, (x, y, x + w, y + h), h // 2, fill)
    text(d, (x + w / 2, y + h / 2), label, size, fg, True, "mm")
    return w


def nav(d, ox, W, active):
    d.rectangle((ox, NAV_Y, ox + W, 1920), fill=CARD)
    labels = ["Home", "Doctors", "Visits", "Health", "Profile"]
    step = W / 5
    for i, name in enumerate(labels):
        cx = ox + step * i + step / 2
        color = BLUE if i == active else MUTED
        d.ellipse((cx - 22, NAV_Y + 28, cx + 22, NAV_Y + 72), fill=color)
        text(d, (cx, NAV_Y + 100), name, 26, color, i == active, "mm")


def title(d, ox, oy, heading, sub=None):
    text(d, (ox + 36, oy + 40), "9:41", 26, MUTED, True)
    text(d, (ox + 36, oy + 100), heading, 52, TEXT, True)
    if sub:
        text(d, (ox + 36, oy + 172), sub, 32, MUTED)


def doctor_row(d, x, y, w, name, spec, meta, button="Book"):
    card(d, x, y, w, 200)
    avatar(d, x + 90, y + 100, 52, BLUE, name.split()[-1][0])
    text(d, (x + 170, y + 40), name, 38, TEXT, True)
    text(d, (x + 170, y + 96), spec, 30, MUTED)
    text(d, (x + 170, y + 140), meta, 28, GREEN, True)
    pill(d, x + w - 150, y + 70, button, size=28, pad=22, h=58)


def home(d, ox, oy, W):
    title(d, ox, oy, "Good morning, Aziza", "How are you feeling today?")
    rrect(d, (ox + 36, oy + 240, ox + W - 36, oy + 330), 30, CARD)
    text(d, (ox + 80, oy + 285), "Search doctors, clinics, services", 30, MUTED, anchor="lm")
    text(d, (ox + 36, oy + 380), "Nearest doctors", 38, TEXT, True)
    doctor_row(d, ox + 36, oy + 440, W - 72, "Dr. Karimov", "Pediatrics", "0.8 km · Available today", "View")
    rrect(d, (ox + 36, oy + 680, ox + W - 36, oy + 880), 30, BLUE)
    text(d, (ox + 76, oy + 720), "Upcoming appointment", 28, (210, 232, 255))
    text(d, (ox + 76, oy + 760), "Dr. Smith · Today 15:30", 42, (255, 255, 255), True)
    pill(d, ox + 76, oy + 818, "Open appointment", (255, 255, 255), BLUE, 24, 20, 48)
    text(d, (ox + 36, oy + 930), "Family", 38, TEXT, True)
    for i, (n, c) in enumerate([("You", BLUE), ("Child 1", TEAL), ("Child 2", WARN), ("Mother", GREEN)]):
        cx = ox + 36 + 80 + i * 185
        avatar(d, cx, oy + 1050, 62, c, n[0])
        text(d, (cx, oy + 1140), n, 26, MUTED, anchor="mm")
    text(d, (ox + 36, oy + 1200), "Quick actions", 38, TEXT, True)
    for i, label in enumerate(["Book doctor", "Emergency"]):
        x = ox + 36 + (i % 2) * ((W - 96) // 2 + 24)
        y = oy + 1260 + (i // 2) * 130
        rrect(d, (x, y, x + (W - 96) // 2, y + 110), 26, (255, 232, 232) if i == 1 else (225, 240, 255))
        text(d, (x + 30, y + 55), label, 30, RED if i == 1 else BLUE, True, "lm")
    nav(d, ox, W, 0)


def map_screen(d, ox, oy, W):
    title(d, ox, oy, "Find a doctor")
    top, bottom = oy + 180, oy + 930
    d.rectangle((ox, top, ox + W, bottom), fill=(226, 238, 243))
    d.polygon([(ox, top + 300), (ox + W, top + 180), (ox + W, top + 250), (ox, top + 380)], fill=(190, 222, 240))
    rrect(d, (ox + 520, top + 420, ox + 760, top + 640), 30, (205, 232, 206))
    for i in range(6):  # roads
        d.line((ox, top + 60 + i * 130, ox + W, top + 100 + i * 120), fill=(255, 255, 255), width=14)
        d.line((ox + 90 + i * 140, top, ox + 40 + i * 150, bottom), fill=(255, 255, 255), width=14)
    for x, y in [(160, 240), (520, 170), (640, 420), (260, 560), (470, 610)]:
        d.ellipse((ox + x - 30, top + y - 30, ox + x + 30, top + y + 30), fill=TEAL, outline=(255, 255, 255), width=6)
    cx, cy = ox + 400, top + 400
    d.ellipse((cx - 56, cy - 56, cx + 56, cy + 56), fill=(31, 122, 224, 60))
    d.ellipse((cx - 22, cy - 22, cx + 22, cy + 22), fill=BLUE, outline=(255, 255, 255), width=6)
    x = ox + 36
    for label, fill, fg in [("Pediatrics", BLUE, CARD), ("Today", CARD, TEXT), ("5 km", CARD, TEXT)]:
        x += pill(d, x, top + 24, label, fill, fg, 28) + 14
    d.rectangle((ox, bottom, ox + W, NAV_Y), fill=BG)
    text(d, (ox + 36, bottom + 30), "Nearby doctors", 36, TEXT, True)
    doctor_row(d, ox + 36, bottom + 90, W - 72, "Dr. Karimov", "Pediatrician · 4.9", "0.8 km · Today 14:00")
    doctor_row(d, ox + 36, bottom + 310, W - 72, "Dr. Ahmedova", "Pediatrician · 4.8", "1.2 km · Tomorrow")
    nav(d, ox, W, 1)


def booking(d, ox, oy, W):
    title(d, ox, oy, "Book appointment")
    card(d, ox + 36, oy + 240, W - 72, 260)
    avatar(d, ox + 130, oy + 370, 70, BLUE, "K")
    text(d, (ox + 230, oy + 300), "Dr. Karimov", 46, TEXT, True)
    text(d, (ox + 230, oy + 365), "Pediatrician · 12 years", 30, MUTED)
    text(d, (ox + 230, oy + 420), "★ 4.9 (428 reviews)", 30, WARN, True)
    text(d, (ox + 36, oy + 560), "Choose date", 38, TEXT, True)
    for i, (day, num) in enumerate([("Mon", 24), ("Tue", 25), ("Wed", 26), ("Thu", 27), ("Fri", 28)]):
        x, on = ox + 36 + i * 150, i == 1
        rrect(d, (x, oy + 620, x + 130, oy + 780), 30, BLUE if on else CARD)
        text(d, (x + 65, oy + 665), day, 28, (255, 255, 255) if on else MUTED, anchor="mm")
        text(d, (x + 65, oy + 730), str(num), 44, (255, 255, 255) if on else TEXT, True, "mm")
    text(d, (ox + 36, oy + 830), "Choose time", 38, TEXT, True)
    for i, t in enumerate(["09:00", "10:30", "12:00", "14:00", "15:00", "16:30"]):
        x, y, on = ox + 36 + (i % 3) * 255, oy + 890 + (i // 3) * 100, i == 3
        rrect(d, (x, y, x + 235, y + 80), 24, TEAL if on else CARD)
        text(d, (x + 117, y + 40), t, 32, (255, 255, 255) if on else TEXT, True, "mm")
    text(d, (ox + 36, oy + 1130), "In person  ·  Online", 30, MUTED)
    rrect(d, (ox + 36, oy + 1220, ox + W - 36, oy + 1320), 30, BLUE)
    text(d, (ox + W / 2, oy + 1270), "Confirm · 150,000 UZS", 36, (255, 255, 255), True, "mm")
    nav(d, ox, W, 2)


def family(d, ox, oy, W):
    title(d, ox, oy, "Child health", "Growth over time")
    for i, (n, c) in enumerate([("Mom", GREEN), ("Dad", BLUE), ("Amina", TEAL), ("Timur", WARN)]):
        cx = ox + 36 + 70 + i * 190
        avatar(d, cx, oy + 300, 56, c, n[0])
        text(d, (cx, oy + 380), n, 26, TEXT if i == 2 else MUTED, i == 2, "mm")
    card(d, ox + 36, oy + 430, W - 72, 520)
    text(d, (ox + 76, oy + 465), "Height", 36, TEXT, True)
    pts = [(0, 0.15), (0.2, 0.3), (0.4, 0.42), (0.6, 0.62), (0.8, 0.72), (1, 0.9)]
    gx, gy, gw, gh = ox + 90, oy + 560, W - 190, 320
    for k in range(4):
        d.line((gx, gy + k * gh / 3, gx + gw, gy + k * gh / 3), fill=(225, 235, 240), width=3)
    xy = [(gx + p * gw, gy + gh - v * gh) for p, v in pts]
    d.line(xy, fill=TEAL, width=10, joint="curve")
    for x, y in xy:
        d.ellipse((x - 14, y - 14, x + 14, y + 14), fill=CARD, outline=TEAL, width=8)
    text(d, (ox + 36, oy + 1000), "Vaccination passport", 38, TEXT, True)
    for i, (v, done) in enumerate([("BCG", 1), ("Hepatitis B", 1), ("Polio", 1), ("MMR", 1), ("Influenza", 0)]):
        y = oy + 1060 + i * 82
        d.ellipse((ox + 40, y, ox + 90, y + 50), fill=GREEN if done else WARN)
        text(d, (ox + 65, y + 25), "✓" if done else "!", 30, (255, 255, 255), True, "mm")
        text(d, (ox + 120, y + 25), v, 32, TEXT, anchor="lm")
    nav(d, ox, W, 3)


def journey(d, ox, oy, W):
    title(d, ox, oy, "Health Journey", "What should I do next?")
    steps = [("Consultation", "Dr. Karimov · Nov 18", 2), ("Laboratory", "Blood test · Nov 20", 2),
             ("Doctor reviewing results", "Expected today", 1), ("Follow-up appointment", "Book by Dec 5", 0),
             ("Repeat laboratory", "In 4 weeks", 0), ("Preventive checkup", "Next spring", 0)]
    x = ox + 90
    d.line((x, oy + 330, x, oy + 330 + 5 * 150), fill=(200, 218, 228), width=8)
    for i, (name, sub, state) in enumerate(steps):
        y = oy + 330 + i * 150
        d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=[(200, 218, 228), BLUE, GREEN][state])
        if state == 2:
            text(d, (x, y), "✓", 36, (255, 255, 255), True, "mm")
        card(d, x + 70, y - 62, W - 250, 124, CARD if state else BG)
        text(d, (x + 100, y - 28), name, 34, TEXT if state else MUTED, True)
        text(d, (x + 100, y + 20), sub, 27, MUTED)
    rrect(d, (ox + 36, oy + 1250, ox + W - 36, oy + 1340), 30, BLUE)
    text(d, (ox + W / 2, oy + 1295), "Book follow-up", 36, (255, 255, 255), True, "mm")
    nav(d, ox, W, 3)


def emergency(d, ox, oy, W):
    title(d, ox, oy, "Emergency")
    rrect(d, (ox + 36, oy + 230, ox + W - 36, oy + 450), 36, RED)
    text(d, (ox + W / 2, oy + 310), "Call emergency services", 42, (255, 255, 255), True, "mm")
    text(d, (ox + W / 2, oy + 380), "Hold to confirm", 28, (255, 215, 215), anchor="mm")
    card(d, ox + 36, oy + 490, W - 72, 760)
    text(d, (ox + 76, oy + 530), "HEALTH ID", 28, MUTED, True)
    text(d, (ox + 76, oy + 580), "Aziza Karimova", 46, TEXT, True)
    for i, (k, v) in enumerate([("Blood group", "A (II) Rh+"), ("Allergies", "Penicillin"),
                                ("Medications", "Vitamin D"), ("Emergency contact", "+998 90 123 45 67")]):
        text(d, (ox + 76, oy + 670 + i * 90), k, 26, MUTED)
        text(d, (ox + 76, oy + 702 + i * 90), v, 32, TEXT, True)
    random.seed(7)  # decorative QR-style block
    qx, qy, cell = ox + W - 340, oy + 560, 12
    for r in range(21):
        for c in range(21):
            finder = (r < 7 and c < 7) or (r < 7 and c > 13) or (r > 13 and c < 7)
            on = (r in (0, 6) or c in (0, 6) or 2 <= r <= 4 and 2 <= c <= 4) if finder else random.random() > 0.5
            if finder and c > 13:
                cc = c - 14
                on = r in (0, 6) or cc in (0, 6) or (2 <= r <= 4 and 2 <= cc <= 4)
            if finder and r > 13:
                rr = r - 14
                on = rr in (0, 6) or c in (0, 6) or (2 <= rr <= 4 and 2 <= c <= 4)
            if on:
                d.rectangle((qx + c * cell, qy + r * cell, qx + c * cell + cell - 1, qy + r * cell + cell - 1), fill=TEXT)
    nav(d, ox, W, 4)


SCREENS = [
    ("01_home", "Your family's health,\nall in one place", "Doctors, visits and records in one app", home),
    ("02_nearest_doctors", "Find doctors\nnear you", "See them on the map, sorted by distance", map_screen),
    ("03_book_appointment", "Book a visit\nin seconds", "Pick a time, in person or online", booking),
    ("04_family_child_health", "Track your\nchildren's growth", "Growth charts and vaccination passport", family),
    ("05_health_journey", "Always know\nwhat's next", "Follow-ups and reminders, step by step", journey),
    ("06_emergency_health_id", "Ready for\nemergencies", "Digital Health ID with blood group and allergies", emergency),
]
