"""Parkingdom Play Store ekran görüntüleri (1920x1080, 16:9) — yakalanan
emülatör kareleri + başlık + marka arka planı; 2 pazarlama karesi.
Kaynak kareler: scratchpad/shots/*.png"""
import os, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

SHOTS = r"C:\Users\adana\AppData\Local\Temp\claude\C--CarParking\e6869539-9d95-4414-b350-af7ef0e476a6\scratchpad\shots"
ICON = r"C:\CarParking\assets\icon"
OUT = r"C:\CarParking\store\play\screenshots"
os.makedirs(OUT, exist_ok=True)

W, H = 1920, 1080
TOP = (28, 78, 190)
BOT = (10, 40, 120)
GOLD = (255, 197, 49)


def font(size, black=True):
    paths = ([r"C:\Windows\Fonts\seguibl.ttf", r"C:\Windows\Fonts\ariblk.ttf"] if black
             else [r"C:\Windows\Fonts\segoeuisb.ttf", r"C:\Windows\Fonts\segoeuib.ttf",
                   r"C:\Windows\Fonts\arialbd.ttf"])
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def bg():
    col = Image.new("RGB", (1, H))
    px = col.load()
    for y in range(H):
        t = y / (H - 1)
        px[0, y] = tuple(int(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3))
    img = col.resize((W, H)).convert("RGBA")
    # üst-sol parıltı
    gl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(gl).ellipse([-400, -500, 1100, 500], fill=(255, 255, 255, 22))
    img.alpha_composite(gl.filter(ImageFilter.GaussianBlur(160)))
    return img


def rounded(im, rad):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, im.size[0], im.size[1]], radius=rad, fill=255)
    im.putalpha(m)
    return im


def star(dr, cx, cy, r, col):
    pts = []
    for i in range(10):
        rr = r if i % 2 == 0 else r * 0.44
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    dr.polygon(pts, fill=col)


def caption(d, head, sub):
    d.text((84, 66), head, font=font(66), fill=(255, 255, 255))
    # altın vurgu çizgisi
    d.rounded_rectangle([88, 150, 88 + 90, 158], radius=4, fill=GOLD)
    if sub:
        d.text((84, 172), sub, font=font(30, False), fill=(198, 216, 245))


def shot_frame(src, head, sub, crop=None):
    img = bg()
    d = ImageDraw.Draw(img)
    caption(d, head, sub)
    s = Image.open(os.path.join(SHOTS, src)).convert("RGBA")
    if crop:
        s = s.crop(crop)
    # karta sığdır
    cardW, cardH = 1760, 800
    k = min(cardW / s.width, cardH / s.height)
    s = s.resize((int(s.width * k), int(s.height * k)), Image.LANCZOS)
    s = rounded(s, 26)
    x = (W - s.width) // 2
    y = 236 + (cardH - s.height) // 2
    # gölge
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([x, y + 10, x + s.width, y + s.height + 22],
                                         radius=26, fill=(0, 0, 0, 130))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(26)))
    # ince kenar
    br = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(br).rounded_rectangle([x - 2, y - 2, x + s.width + 2, y + s.height + 2],
                                         radius=28, outline=(255, 255, 255, 40), width=3)
    img.alpha_composite(br)
    img.alpha_composite(s, (x, y))
    return img.convert("RGB")


def stat_tile(d, x, y, w, h, big, small):
    d.rounded_rectangle([x, y, x + w, y + h], radius=22, fill=(255, 255, 255, 18),
                        outline=(255, 255, 255, 40), width=2)
    f = font(96)
    tw = d.textlength(big, font=f)
    d.text((x + (w - tw) / 2, y + 34), big, font=f, fill=GOLD)
    f2 = font(30, False)
    tw2 = d.textlength(small, font=f2)
    d.text((x + (w - tw2) / 2, y + h - 66), small, font=f2, fill=(220, 232, 250))


def frame_stats():
    img = bg()
    d = ImageDraw.Draw(img)
    d.text((84, 70), "EVERYTHING YOU NEED TO PARK", font=font(60), fill=(255, 255, 255))
    d.rounded_rectangle([88, 152, 178, 160], radius=4, fill=GOLD)
    tiles = [("150", "HAND-CRAFTED LEVELS"), ("5", "UNIQUE FLOORS"),
             ("5", "CAR CLASSES"), ("3", "STARS TO EARN")]
    w, h, gap = 400, 300, 40
    total = 4 * w + 3 * gap
    x0 = (W - total) // 2
    for i, (b, s) in enumerate(tiles):
        stat_tile(d, x0 + i * (w + gap), 320, w, h, b, s)
    d.text((84, 700), "Offline · Free to play · Real driving physics",
           font=font(38, False), fill=(206, 222, 248))
    return img.convert("RGB")


def frame_cta():
    img = bg()
    d = ImageDraw.Draw(img)
    ic = Image.open(os.path.join(ICON, "icon.png")).convert("RGBA").resize((420, 420), Image.LANCZOS)
    img.alpha_composite(ic, (150, (H - 420) // 2))
    x = 650
    d.text((x, 300), "RULE EVERY SPOT.", font=font(84), fill=(255, 255, 255))
    d.text((x, 400), "CLAIM THE CROWN.", font=font(84), fill=GOLD)
    for i in range(3):
        star(d, x + 34 + i * 78, 560, 32, GOLD)
    d.text((x + 250, 534), "150 levels of parking mastery", font=font(36, False),
           fill=(214, 228, 250))
    # store rozet
    d.rounded_rectangle([x, 650, x + 360, 726], radius=38, fill=(255, 255, 255))
    d.text((x + 40, 668), "DOWNLOAD FREE", font=font(30), fill=(20, 60, 150))
    return img.convert("RGB")


PLAN = [
    ("01_menu.png", "PARK LIKE A KING", "150 hand-crafted parking levels", None),
    ("12_game_lot.png", "NAIL EVERY SPOT", "Straight, reverse & parallel parking", None),
    ("10_game_city.png", "BEAT REAL CITY TRAFFIC", "Dodge moving cars and pedestrians", None),
    ("11_game_night.png", "DRIVE DAY OR NIGHT", "Headlights light the way", None),
    ("07_game_snow.png", "5 FLOORS, 5 WORLDS", "Lots, streets, garages, city & snow", None),
    ("09_game_evening.png", "REALISTIC DRIVING PHYSICS", "Every steer and every inch counts", None),
    ("03_levels.png", "150 LEVELS TO CONQUER", "Earn 3 stars on every level", None),
    ("05_sport.png", "5 CAR CLASSES", "From hatchback to roaring sports car", None),
    ("06_truck.png", "UNLOCK BIGGER RIDES", "Master the heavy pickup truck", None),
    ("07_game_snow.png", "REAL WHEEL, PEDALS & GEARS", "Steer, brake and shift P-R-N-D",
     (900, 470, 2400, 1080)),
]

n = 1
for src, head, sub, crop in PLAN:
    shot_frame(src, head, sub, crop).save(os.path.join(OUT, f"{n:02d}.png"))
    n += 1
frame_stats().save(os.path.join(OUT, f"{n:02d}.png")); n += 1
frame_cta().save(os.path.join(OUT, f"{n:02d}.png")); n += 1
print("wrote", n - 1, "screenshots")
