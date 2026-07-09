# Car Parking — Flutter + Flame Oyunu

2D üstten görünümlü, fizik tabanlı araba park etme oyunu. Hedef platform Android;
geliştirme/test Windows masaüstü ve web önizleme üzerinden yapılır.

## Mimari

- `lib/main.dart` — Kök navigasyon: `RootScreen` menü ↔ oyun geçişi + `Progress`
  yükleme; `GamePage` bir leveli oynatır, "Sonraki"de `ParkingGame`'i yeni index'le
  yeniden kurar (ValueKey).
- `lib/game/level.dart` — 150 bölüm (`levelAt(index)`, `Random(index)` sabit).
  **Kat 1 (0–29) elle tasarlandı** (`_kat1` tablosu: her bölüme hedef duvarı,
  darlık, harita, engel şiddeti, süre); Kat 2+ prosedürel (`_designFor`). Yoğun
  **dolu otopark**: üst/alt sıra (veya sol/sağ sütun) + **merkez ada** → dar
  aisle'lar; tek boş yer hedef. Ana araç spotun önündeki aisle'da yana kaydırılmış
  doğar (sıkışmadan). Hedef duvarı düz/geri/yan park belirler. Kamera yakın (zoom 24).
- `lib/game/car_types.dart` — 5 araç sınıfı (hatchback→kamyonet), her 30 bölümde bir
  (`carTypeFor`). Boyut + renk + **sprite** + UI accent + sürüş çarpanları.
- `lib/game/parking_game.dart` — `Forge2DGame` alt sınıfı: level'den kurulum, giriş
  birleştirme, kamera, park kontrolü + yıldız, **can/ölüm** (`health`, `failed`),
  HUD'un dinlediği `ValueNotifier`'lar, onComplete/onRequestNext/onRequestMenu.
- `lib/game/progress.dart` — `shared_preferences` ile level başına en iyi yıldız;
  N açık if N-1 ≥ 1 yıldız.
- `lib/game/car.dart` — Oyuncu aracı. **Fizik: tek rigid body + 4 sanal lastik**;
  boyut `CarType`'a bağlı. game-feel `tuning.dart` → `CarTuning`. `drawCar()`
  **gerçek sprite** çizer (Kenney/Unlucky, `assets/images/`; `spriteKey` verilir),
  yoksa vektör yedek. Park/trafik araçları renge göre sprite seçer (`spriteForColor`).
  Zemin: seamless asfalt dokusu (ambientCG). Görsel kaynaklar `assets/images/CREDITS.md`.
- `lib/game/track.dart` — `buildLevel(LevelDef)`; `Wall`, `ParkedCar` (park çizgili),
  `Cone` (dinamik/devrilebilir, hasar sayar), `MovingCar` (kinematik yol takip),
  `MovingBarrier` (kayan/döner), `AsphaltDetail` (arenaya göre), hedef `ParkingSpot`.
- `lib/game/particles.dart` — Lastik dumanı, egzoz, çarpışma kıvılcım/parça, park
  konfetisi.
- `lib/game/game_audio.dart` — `flame_audio` üzerinden ses. Motor: TEK gerçek
  kayıt loop'u (`engine_loop.wav`), devir `setPlaybackRate` (0.75–1.9×) ile
  sürülür. Perdenin gerçekten değişmesi için Android'de `PlayerMode.lowLatency`
  (SoundPool), web'de `web/index.html`'deki prototip yaması playbackRate
  atamalarında `preservesPitch=false` yapar (audioplayers'ın <audio>
  elemanları DOM'da değil). Gıcırtı `Car.skidIntensity`'yi dinler;
  çarpışma/park tek atımlık.
  Web autoplay engeli: loop'lar ilk kullanıcı girişinde başlar. Rate/hacim
  yazımları 55 ms aralıkla (zipper önleme). Sesler gerçek CC0 kayıtlar
  (kaynaklar `assets/audio/CREDITS.md`'de). HUD'daki hoparlör düğmesi
  `GameAudio.muted`'ı değiştirir. `tool/gen_sounds.py` sadece success.wav +
  sentezlenmiş yedekler içindir (gerçek kayıtların üzerine yazar, dikkat).
- `lib/ui/hud.dart` — Flutter overlay: durum çubuğu (hız/can/süre/araç), dokunmatik
  kontroller (direksiyon+pedallar+vites), çarpışma flaşı, başarı kartı (yıldız +
  Tekrar/Sonraki/Menü), ölüm kartı.
- `lib/ui/level_select.dart` — Otopark-kat metaforu: 5 araç tier'ı, araç silueti
  banner, park-yeri tarzı bölüm kartları, ilerleme.

## Konvansiyonlar

- Dünya birimi metre; araç 1.8×4.0 m. Ekranda +y aşağı; araç ileri yönü yerel (0,-1);
  pozitif açı saat yönü.
- Fizik gövdesi olan her bileşen `BodyDef.userData = this` atar (çarpışma dispatch
  için gerekli).
- **UI metinleri İngilizce** (kullanıcı 2026-07-08'de oyunu tamamen İngilizce
  yaptı: araç adları, ipuçları, durum mesajları, menü, HUD). Kod yorumları Türkçe.
- **PowerShell ile dosya içeriği düzenleme yapma** — Türkçe karakterler bozuluyor
  (encoding). Her zaman Edit/Write araçlarını kullan.

## Komutlar

- Analiz: `flutter analyze`
- Web önizleme: `.claude/launch.json` → `car-parking-web` (port 43217)
- Windows: `flutter run -d windows`

## Yol haritası

Tamam: sürüş prototipi, ses, partiküller/cila, **150 bölüm + yıldız + kayıt**,
**5 araç sınıfı**, **can/ölüm sistemi**, kalabalık/dolu prosedürel haritalar,
tier'lı level seçim UI.

Sıradaki fazlar (kullanıcı önceliği):
- **FAZ 2 — Gerçekçi kontroller**: analog gaz/fren (basınç/ramp), daha gerçek
  direksiyon hissi, vites (el freni / P-R-N-D).
- **FAZ 3 — Büyük şehir**: harita büyüsün, yollar/kavşaklar, akan trafik,
  gerçekçi şehir otoparkları.
- Meta (garaj, günlük görevler), yayın (Android build, ikon, mağaza).
