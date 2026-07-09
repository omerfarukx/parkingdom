"""Car Parking oyunu icin sentezlenmis CC0 ses efektleri uretir.

DIKKAT: assets/audio'daki motor/gicirti/carpisma sesleri artik gercek CC0
kayitlardan geliyor (bkz. assets/audio/CREDITS.md). Bu betigi calistirmak
onlarin UZERINE sentezlenmis (dusuk kaliteli) surumleri yazar. Guncel
uretimde sadece success.wav bu betikten cikmadir.

Cikti: C:/CarParking/assets/audio/*.wav (22050 Hz, mono, 16-bit)

Motor sesi 3 farkli devirde ayri loop olarak uretilir; oyun icinde
hacim gecisiyle (crossfade) perde degisimi saglanir. Loop'larin dikissiz
olmasi icin tum bilesenler sure ile periyodiktir (gurultu bile, rastgele
fazli / frekansi 1/sure'nin katina yuvarlanmis sinuslerden sentezlenir).
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 22050
OUT = Path(r"C:\CarParking\assets\audio")
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(42)


def write_wav(name, samples, peak=0.85):
    m = max(abs(s) for s in samples) or 1.0
    scale = peak / m
    data = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767))
        for s in samples
    )
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print(f"{name}: {len(samples)/SR:.2f}s, {len(data)+44} bytes")


def periodic_noise(n_samples, duration, f_lo, f_hi, n_partials=40):
    """Dikissiz loop'lanabilir gurultu: frekanslari 1/duration'in tam
    katlarina oturtulmus rastgele fazli sinus toplami."""
    partials = []
    for _ in range(n_partials):
        f = rng.uniform(f_lo, f_hi)
        k = max(1, round(f * duration))
        partials.append((k / duration, rng.uniform(0, 2 * math.pi)))
    out = []
    for i in range(n_samples):
        t = i / SR
        s = sum(math.sin(2 * math.pi * f * t + ph) for f, ph in partials)
        out.append(s / n_partials)
    return out


def engine_loop(name, base_f):
    """4 zamanli motor karakteri: temel frekansin harmonikleri + yari
    frekansta ateşleme modulasyonu + hafif mekanik gurultu."""
    # Periyot 2/base_f (f/2 modulasyonu yuzunden); tam kat sure sec
    period = 2.0 / base_f
    duration = round(1.6 / period) * period
    n = round(duration * SR)
    noise = periodic_noise(n, duration, base_f * 6, base_f * 30, 30)
    out = []
    for i in range(n):
        t = i / SR
        # Harmonik dizi — alt harmonikler baskin, motor homurtusu
        s = (1.00 * math.sin(2 * math.pi * base_f * t)
             + 0.55 * math.sin(2 * math.pi * base_f * 2 * t)
             + 0.30 * math.sin(2 * math.pi * base_f * 3 * t)
             + 0.18 * math.sin(2 * math.pi * base_f * 4 * t)
             + 0.10 * math.sin(2 * math.pi * base_f * 6 * t))
        # Atesleme vurgusu (f/2) — "gurul gurul" hissi
        mod = 0.72 + 0.28 * math.sin(2 * math.pi * (base_f / 2) * t)
        out.append(s * mod + noise[i] * 0.35)
    write_wav(name, out, peak=0.80)


def skid_loop():
    """Lastik gicirtisi: vibratolu ciglik tonu + bant gurultusu."""
    duration = 1.0
    n = round(duration * SR)
    noise = periodic_noise(n, duration, 1200, 4200, 50)
    out = []
    for i in range(n):
        t = i / SR
        # Vibrato hizi tam sayi (7 Hz) → dikissiz loop
        vib = math.sin(2 * math.pi * 7 * t)
        f = 1050 + 90 * vib
        squeal = math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 2 * t)
        # Genlik dalgalanmasi da periyodik (3 Hz)
        amp = 0.8 + 0.2 * math.sin(2 * math.pi * 3 * t + 1.0)
        out.append((squeal * 0.55 + noise[i] * 1.6) * amp)
    write_wav("skid_loop.wav", out, peak=0.70)


def crash():
    """Carpisma: gurultu patlamasi + alcak frekansli 'gum' + metalik tinlama."""
    duration = 0.7
    n = round(duration * SR)
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    # Basit tek kutuplu alcak geciren — gurultuyu tok yapar
    lp = 0.0
    for i in range(n):
        lp += 0.25 * (noise[i] - lp)
        noise[i] = lp
    out = []
    for i in range(n):
        t = i / SR
        burst = noise[i] * 3.5 * math.exp(-t * 16)
        thump_f = 70 * math.exp(-t * 3)  # asagi kayan pes vurus
        thump = math.sin(2 * math.pi * thump_f * t) * math.exp(-t * 9)
        clank = (math.sin(2 * math.pi * 620 * t) + 0.6 * math.sin(2 * math.pi * 917 * t)) \
            * math.exp(-t * 22) * 0.5
        out.append(burst + thump * 1.2 + clank)
    write_wav("crash.wav", out, peak=0.92)


def success():
    """Park basarisi: neseli yukselen arpej (C5-E5-G5-C6)."""
    notes = [523.25, 659.25, 783.99, 1046.50]
    duration = 1.3
    n = round(duration * SR)
    out = [0.0] * n
    for k, f in enumerate(notes):
        start = k * 0.13
        for i in range(round(start * SR), n):
            t = i / SR - start
            env = math.exp(-t * 4.0) * min(1.0, t * 90)
            tone = (math.sin(2 * math.pi * f * t)
                    + 0.35 * math.sin(2 * math.pi * f * 2 * t)
                    + 0.12 * math.sin(2 * math.pi * f * 3 * t))
            out[i] += tone * env * (1.15 if k == len(notes) - 1 else 0.8)
    write_wav("success.wav", out, peak=0.75)


engine_loop("engine_low.wav", 72)
engine_loop("engine_mid.wav", 112)
engine_loop("engine_high.wav", 164)
skid_loop()
crash()
success()
print("Tamam.")
