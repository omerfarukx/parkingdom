"""Parkingdom mağaza grafikleri: 512 hi-res ikon (full-bleed) + 1024x500
feature graphic. gen_icon.py çıktısı assets/icon/{bg,fg}.png kullanır."""
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = r"C:\CarParking"
ICON = os.path.join(ROOT, "assets", "icon")
OUT = os.path.join(ROOT, "store", "play")
os.makedirs(OUT, exist_ok=True)

GOLD = (255, 197, 49)


def font(size, black=True):
    paths = ([r"C:\Windows\Fonts\seguibl.ttf", r"C:\Windows\Fonts\ariblk.ttf"]
             if black else [r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arialbd.ttf"])
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


bg = Image.open(os.path.join(ICON, "bg.png")).convert("RGBA")   # 1024 full-bleed gradyan
fg = Image.open(os.path.join(ICON, "fg.png")).convert("RGBA")   # 1024 sahne (şeffaf)

# --- 512 hi-res store icon (full-bleed, köşe maskesi YOK) ---
play_icon = bg.copy()
play_icon.alpha_composite(fg)
play_icon.convert("RGB").resize((512, 512), Image.LANCZOS).save(
    os.path.join(OUT, "icon_512.png"))

# --- Feature graphic 1024x500 ---
W, H = 1024, 500
feat = bg.resize((W, W), Image.LANCZOS).crop((0, (W - H) // 2, W, (W - H) // 2 + H)).convert("RGBA")
# sağ tarafa araç sahnesi
car = fg.resize((520, 520), Image.LANCZOS)
feat.alpha_composite(car, (W - 500, (H - 520) // 2 + 6))
# sol metin bloğu için hafif koyu degrade
scrim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ds = ImageDraw.Draw(scrim)
for x in range(W):
    a = int(150 * max(0, 1 - x / (W * 0.7)))
    ds.line([(x, 0), (x, H)], fill=(6, 20, 55, a))
feat.alpha_composite(scrim)

d = ImageDraw.Draw(feat)
# rozet
badge = font(20, black=False)
bx, by = 60, 92
btxt = "150 LEVELS  ·  5 CAR CLASSES"
d.rounded_rectangle([bx, by, bx + d.textlength(btxt, font=badge) + 40, by + 44],
                    radius=22, outline=(150, 190, 255, 255), width=2,
                    fill=(47, 123, 255, 60))
d.text((bx + 20, by + 9), btxt, font=badge, fill=(200, 220, 255))
# başlık
title = font(92)
d.text((58, 150), "PARKINGDOM", font=title, fill=(255, 255, 255))
# taç vurgusu (başlık üstünde küçük)
# slogan
sub = font(34, black=False)
d.text((62, 262), "Rule every spot. Claim the crown.", font=sub, fill=(210, 224, 245))
# yıldızlar (poligon — font glyph'ine güvenme)
import math as _m


def _star(dr, cx, cy, r, col):
    pts = []
    for i in range(10):
        rr = r if i % 2 == 0 else r * 0.44
        a = -_m.pi / 2 + i * _m.pi / 5
        pts.append((cx + rr * _m.cos(a), cy + rr * _m.sin(a)))
    dr.polygon(pts, fill=col)


for i in range(3):
    _star(d, 78 + i * 52, 356, 20, GOLD)
cta = font(26, black=False)
d.text((250, 340), "Master 150 parking levels", font=cta, fill=(230, 238, 250))

feat.convert("RGB").save(os.path.join(OUT, "feature_1024x500.png"))
print("wrote:", os.listdir(OUT))
