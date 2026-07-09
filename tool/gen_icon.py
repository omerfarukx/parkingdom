"""PARKINGDOM launcher icon — cilalı 3/4 perspektif araç (fake-3D: gradyan +
specular + cam yansıması), park cebi + altın taç, derin mavi stüdyo zemini.
Rakip hyper-casual park oyunu ikonları (Bus Madness/Dr Parking) estetiği.
Legacy + adaptive (fg/bg) çıktı verir."""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = r"C:\CarParking"
OUT = os.path.join(ROOT, "assets", "icon")
os.makedirs(OUT, exist_ok=True)

SS = 3
S = 1024
N = S * SS

BRAND_TOP = (96, 162, 255)
BRAND_MID = (48, 112, 235)
BRAND_BOT = (16, 62, 165)
GOLD = (255, 197, 49)
GOLD_HI = (255, 228, 140)

# Araç paleti (kırmızı, hacimli)
BODY_HI = (255, 108, 92)
BODY = (228, 58, 50)
BODY_LO = (150, 26, 22)
GLASS_HI = (120, 170, 210)
GLASS_LO = (24, 44, 72)


def col_ramp(h, ct, cb, y0, y1):
    col = Image.new("RGB", (1, h))
    px = col.load()
    for y in range(h):
        if y <= y0:
            t = 0.0
        elif y >= y1:
            t = 1.0
        else:
            t = (y - y0) / (y1 - y0)
        px[0, y] = tuple(int(ct[i] + (cb[i] - ct[i]) * t) for i in range(3))
    return col


def fill_grad(mask, ct, cb):
    """L mask -> dikey gradyanla (üst ct, alt cb) dolu RGBA."""
    bb = mask.getbbox()
    if not bb:
        return Image.new("RGBA", mask.size, (0, 0, 0, 0))
    ramp = col_ramp(mask.size[1], ct, cb, bb[1], bb[3]).resize(mask.size).convert("RGBA")
    ramp.putalpha(mask)
    return ramp


def Lmask():
    return Image.new("L", (N, N), 0)


def radial(size, center, radius, color):
    lay = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(lay).ellipse(
        [center[0] - radius, center[1] - radius,
         center[0] + radius, center[1] + radius], fill=color)
    return lay.filter(ImageFilter.GaussianBlur(radius * 0.4))


def crown(draw, cx, base_y, w, h):
    x0, x1 = cx - w / 2, cx + w / 2
    baseY = base_y + h
    tipY = base_y + h * 0.06
    midY = base_y + h * 0.5
    cTipY = base_y - h * 0.18
    draw.polygon([(x0, baseY), (x0, tipY), (x0 + w * 0.27, midY),
                  (cx, cTipY), (x1 - w * 0.27, midY), (x1, tipY), (x1, baseY)], fill=GOLD)
    bh = h * 0.30
    draw.rounded_rectangle([x0, baseY - bh, x1, baseY + bh * 0.35], radius=bh * 0.5, fill=GOLD)
    jr = w * 0.085
    for (jx, jy) in [(x0, tipY), (cx, cTipY), (x1, tipY)]:
        draw.ellipse([jx - jr, jy - jr, jx + jr, jy + jr], fill=GOLD_HI)


def car(cx, cy, CW, CH):
    """Cilalı ön-3/4 (yüksek açı) araç → şeffaf N×N katman."""
    L = Image.new("RGBA", (N, N), (0, 0, 0, 0))

    # Zemin gölgesi
    sh = radial((N, N), (cx, cy + CH * 0.52), CW * 0.62, (0, 0, 0, 150))
    sh = sh.resize((N, N))
    # elips gölge (yassı)
    sd = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sd).ellipse([cx - CW * 0.52, cy + CH * 0.40, cx + CW * 0.52, cy + CH * 0.62],
                               fill=(0, 0, 0, 120))
    L.alpha_composite(sd.filter(ImageFilter.GaussianBlur(CW * 0.04)))

    # Tekerlekler (altta, gövde arkasında)
    wheels = Lmask()
    dw = ImageDraw.Draw(wheels)
    ww, wh = CW * 0.16, CH * 0.16
    wy = cy + CH * 0.30
    dw.rounded_rectangle([cx - CW * 0.48, wy, cx - CW * 0.48 + ww, wy + wh], radius=wh * 0.4, fill=255)
    dw.rounded_rectangle([cx + CW * 0.48 - ww, wy, cx + CW * 0.48, wy + wh], radius=wh * 0.4, fill=255)
    L.alpha_composite(fill_grad(wheels, (60, 60, 66), (20, 20, 24)))

    # Ana gövde
    body = Lmask()
    db = ImageDraw.Draw(body)
    db.rounded_rectangle([cx - CW * 0.5, cy - CH * 0.30, cx + CW * 0.5, cy + CH * 0.46],
                         radius=CW * 0.30, fill=255)
    L.alpha_composite(fill_grad(body, BODY_HI, BODY_LO))

    # Kabin/tavan (üstte, biraz dar)
    cab = Lmask()
    dc = ImageDraw.Draw(cab)
    dc.rounded_rectangle([cx - CW * 0.36, cy - CH * 0.52, cx + CW * 0.36, cy + CH * 0.0],
                         radius=CW * 0.26, fill=255)
    L.alpha_composite(fill_grad(cab, (255, 120, 104), BODY))

    # Ön cam (trapez, koyu cam) + yansıma
    ws = Lmask()
    dws = ImageDraw.Draw(ws)
    dws.polygon([(cx - CW * 0.28, cy - CH * 0.06), (cx + CW * 0.28, cy - CH * 0.06),
                 (cx + CW * 0.22, cy - CH * 0.42), (cx - CW * 0.22, cy - CH * 0.42)], fill=255)
    L.alpha_composite(fill_grad(ws, GLASS_HI, GLASS_LO))
    # Cam yansıması (beyaz çapraz şerit, camla sınırlı)
    refl = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(refl).polygon(
        [(cx - CW * 0.24, cy - CH * 0.10), (cx - CW * 0.10, cy - CH * 0.10),
         (cx - CW * 0.02, cy - CH * 0.42), (cx - CW * 0.16, cy - CH * 0.42)],
        fill=(255, 255, 255, 90))
    ra = ImageChops.multiply(refl.split()[3], ws)
    refl.putalpha(ra)
    L.alpha_composite(refl)

    # Kaput highlight (camın altında yumuşak beyaz)
    hood = radial((N, N), (cx, cy + CH * 0.14), CW * 0.30, (255, 255, 255, 46))
    ha = ImageChops.multiply(hood.split()[3], body)
    hh = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    hh.putalpha(ha)
    L.alpha_composite(hh)

    # Izgara (koyu şerit)
    dg = ImageDraw.Draw(L)
    dg.rounded_rectangle([cx - CW * 0.24, cy + CH * 0.22, cx + CW * 0.24, cy + CH * 0.32],
                         radius=CH * 0.05, fill=(28, 24, 26, 255))

    # Farlar (parlak)
    for sgn in (-1, 1):
        hx = cx + sgn * CW * 0.34
        hy = cy + CH * 0.20
        hlm = Lmask()
        ImageDraw.Draw(hlm).ellipse([hx - CW * 0.11, hy - CH * 0.07,
                                     hx + CW * 0.11, hy + CH * 0.07], fill=255)
        L.alpha_composite(fill_grad(hlm, (255, 255, 245), (150, 200, 235)))
        # specular nokta
        ImageDraw.Draw(L).ellipse([hx - CW * 0.04, hy - CH * 0.05,
                                   hx + CW * 0.02, hy + CH * 0.0], fill=(255, 255, 255, 235))

    # Omuz specular (üst çapraz beyaz parıltı, gövdeyle sınırlı)
    spec = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(spec).ellipse([cx - CW * 0.46, cy - CH * 0.34, cx + CW * 0.0, cy + CH * 0.05],
                                 fill=(255, 255, 255, 60))
    spec = spec.filter(ImageFilter.GaussianBlur(CW * 0.03))
    sa = ImageChops.multiply(spec.split()[3], ImageChops.add(body, cab))
    ss2 = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    ss2.putalpha(sa)
    L.alpha_composite(ss2)

    return L


def scene(scale, cx=None, cy=None):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    cx = cx or N / 2
    unit = N * scale
    CW, CH = unit * 0.62, unit * 0.56
    ccy = N * 0.55 + unit * 0.04

    # Park cebi (perspektif: yukarıda dar) + parıltı
    img.alpha_composite(radial((N, N), (cx, ccy + CH * 0.1), unit * 0.5, (255, 205, 90, 70)))
    d = ImageDraw.Draw(img)
    lw = int(unit * 0.028)
    by = ccy + CH * 0.6
    ty = ccy - CH * 0.5
    d.line([(cx - CW * 0.78, by), (cx - CW * 0.5, ty)], fill=(255, 255, 255, 235), width=lw)
    d.line([(cx + CW * 0.78, by), (cx + CW * 0.5, ty)], fill=(255, 255, 255, 235), width=lw)

    img.alpha_composite(car(cx, ccy, CW, CH))

    # Taç
    crown(ImageDraw.Draw(img), cx, ty - unit * 0.16, CW * 0.5, unit * 0.13)
    return img


def bg_grad():
    stops = [(0.0, BRAND_TOP), (0.5, BRAND_MID), (1.0, BRAND_BOT)]
    col = Image.new("RGB", (1, N))
    px = col.load()
    for y in range(N):
        t = y / (N - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0)
                px[0, y] = tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(3))
                break
    return col.resize((N, N)).convert("RGBA")


# --- Background ---
bg = bg_grad()
bg.alpha_composite(radial((N, N), (N * 0.5, N * 0.4), N * 0.5, (255, 255, 255, 26)))
bg.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "bg.png"))

# --- Foreground (safe zone) ---
fg = Image.new("RGBA", (N, N), (0, 0, 0, 0))
fg.alpha_composite(scene(0.58))
fg.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "fg.png"))

# --- Legacy icon ---
icon = bg_grad()
icon.alpha_composite(radial((N, N), (N * 0.5, N * 0.42), N * 0.5, (255, 255, 255, 30)))
vig = Image.new("RGBA", (N, N), (0, 0, 0, 0))
ImageDraw.Draw(vig).rounded_rectangle([0, 0, N, N], radius=int(N * 0.2246),
                                      outline=(0, 0, 0, 90), width=int(N * 0.09))
icon.alpha_composite(vig.filter(ImageFilter.GaussianBlur(N * 0.05)))
icon.alpha_composite(scene(0.72))
# üst cam parlaklığı
gl = Image.new("RGBA", (N, N), (0, 0, 0, 0))
ImageDraw.Draw(gl).ellipse([-N * 0.25, -N * 0.35, N * 0.75, N * 0.4], fill=(255, 255, 255, 26))
icon.alpha_composite(gl.filter(ImageFilter.GaussianBlur(N * 0.06)))
mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, N, N], radius=int(N * 0.2246), fill=255)
icon.putalpha(mask)
icon.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "icon.png"))

print("wrote:", os.listdir(OUT))
