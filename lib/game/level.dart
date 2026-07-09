import 'dart:math';
import 'dart:ui';

import 'package:flame_forge2d/flame_forge2d.dart';

import 'car_types.dart';
import 'city.dart';

/// Bölümün geçtiği ortam/tema. Otopark = klasik lot; cadde = şehir dünyası
/// (yol, ışık, akan trafik, yayalar).
enum LevelEnv { lot, city }

/// Kat (araç sınıfı) başına görsel atmosfer: asfalt üstü renk washi, bina
/// paleti, vinyet yoğunluğu. Her kat farklı bir dünya hissettirir.
class LevelTheme {
  const LevelTheme({
    required this.name,
    required this.ambient,
    required this.buildings,
    required this.lineColor,
    this.vignette = 0x40000000,
    this.snow = false,
    this.headlights = false,
  });
  final String name;
  final Color ambient; // asfalt üstü atmosfer washi (şeffaf olabilir)
  final List<Color> buildings;
  final Color lineColor; // park çizgisi / şerit tonu
  final int vignette; // köşe karartma ARGB
  final bool snow; // kar taneleri (Kat 5)
  final bool headlights; // araç farları (karanlık temalar)
}

// Kat 1 — Gündüz otopark (nötr, ferah); aynı zamanda LevelDef varsayılanı.
const LevelTheme _defaultTheme = LevelTheme(
  name: 'Gündüz',
  ambient: Color(0x00000000),
  buildings: [Color(0xFF5A6470), Color(0xFF667080), Color(0xFF6B6560)],
  lineColor: Color(0x59FFFFFF),
  vignette: 0x33000000,
);

const List<LevelTheme> _themes = [
  _defaultTheme,
  // Kat 2 — Akşam (sıcak turuncu)
  LevelTheme(
    name: 'Akşam',
    ambient: Color(0x2EFF8A3D),
    buildings: [Color(0xFF6B5548), Color(0xFF7A5A50), Color(0xFF5E5048)],
    lineColor: Color(0x66FFE0B2),
    vignette: 0x4D1A0E06,
  ),
  // Kat 3 — Şehir (serin gündüz)
  LevelTheme(
    name: 'Şehir',
    ambient: Color(0x1A2A3550),
    buildings: [Color(0xFF4E5964), Color(0xFF5A5060), Color(0xFF4A5560)],
    lineColor: Color(0x66FFFFFF),
    vignette: 0x400A0F18,
  ),
  // Kat 4 — Gece / neon (koyu mavi)
  LevelTheme(
    name: 'Gece',
    ambient: Color(0x66101A34),
    buildings: [Color(0xFF232A44), Color(0xFF2A2440), Color(0xFF1E2A3A)],
    lineColor: Color(0x7358E0FF),
    vignette: 0x77030512,
    headlights: true,
  ),
  // Kat 5 — Kar / liman (soğuk beyaz)
  LevelTheme(
    name: 'Kar',
    ambient: Color(0x40B8CADE),
    buildings: [Color(0xFF6A7480), Color(0xFF74808C), Color(0xFF808A94)],
    lineColor: Color(0x88FFFFFF),
    vignette: 0x33203038,
    snow: true,
  ),
];

LevelTheme _themeFor(int index) =>
    _themes[(index ~/ 30).clamp(0, _themes.length - 1)];

/// Bir levelin tüm statik ve dinamik içeriğini tanımlayan veri sınıfı.
class LevelDef {
  LevelDef({
    required this.name,
    required this.hint,
    required this.arena,
    required this.carStart,
    this.carStartAngle = 0,
    required this.spot,
    this.walls = const [],
    this.parkedCars = const [],
    this.cones = const [],
    this.movingCars = const [],
    this.barriers = const [],
    this.bays = const [],
    this.coins = const [],
    this.env = LevelEnv.lot,
    this.city,
    Vector2? aiCarSize,
    this.theme = _defaultTheme,
    required this.parTime,
  }) : aiCarSize = aiCarSize ?? Vector2(1.8, 4.0);

  final String name;
  final String hint;
  final Vector2 arena;
  final Vector2 carStart;
  final double carStartAngle;
  final SpotDef spot;
  final List<WallDef> walls;
  final List<ParkedCarDef> parkedCars;
  final List<ConeDef> cones;
  final List<BayDef> bays;
  final List<CoinDef> coins;
  final List<MovingCarDef> movingCars;
  final List<BarrierDef> barriers;
  final LevelEnv env;
  final CityDef? city;
  final Vector2 aiCarSize; // park/AI araç boyutu (o katın aracıyla aynı)
  final LevelTheme theme; // kata özel görsel atmosfer
  final double parTime;
}

class SpotDef {
  SpotDef(this.center, {this.angle = 0, this.width = 3.0, this.depth = 5.0});
  final Vector2 center;
  final double angle;
  final double width;
  final double depth;
}

class WallDef {
  WallDef(this.center, this.size);
  final Vector2 center;
  final Vector2 size;
}

class ParkedCarDef {
  ParkedCarDef(this.position, {this.angle = 0, required this.color});
  final Vector2 position;
  final double angle;
  final Color color;
}

class ConeDef {
  ConeDef(this.position);
  final Vector2 position;
}

/// Toplanabilir coin — araç üstünden geçince alınır (para ekonomisi).
class CoinDef {
  CoinDef(this.position);
  final Vector2 position;
}

/// Boş (işaretli) park yeri — sürülebilir alanı okunur kılar. Salt görsel:
/// zemine park çizgisi çizilir, hedef değildir.
class BayDef {
  BayDef(this.center, {this.angle = 0, this.width = 2.6, this.depth = 5.0});
  final Vector2 center;
  final double angle;
  final double width;
  final double depth;
}

class MovingCarDef {
  MovingCarDef({
    required this.path,
    this.speed = 3.0,
    this.loop = false,
    this.startReversed = false,
    required this.color,
  });
  final List<Vector2> path;
  final double speed;
  final bool loop;
  final bool startReversed;
  final Color color;
}

class BarrierDef {
  BarrierDef.slide({
    required this.from,
    required this.to,
    required this.size,
    this.speed = 2.0,
  })  : rotating = false,
        pivot = Vector2.zero(),
        length = 0,
        thickness = 0,
        minAngle = 0,
        maxAngle = 0,
        omega = 0;

  BarrierDef.rotate({
    required this.pivot,
    required this.length,
    this.thickness = 0.45,
    required this.minAngle,
    required this.maxAngle,
    this.omega = 1.2,
  })  : rotating = true,
        from = Vector2.zero(),
        to = Vector2.zero(),
        size = Vector2.zero(),
        speed = 0;

  final bool rotating;
  final Vector2 from;
  final Vector2 to;
  final Vector2 size;
  final double speed;
  final Vector2 pivot;
  final double length;
  final double thickness;
  final double minAngle;
  final double maxAngle;
  final double omega;
}

/// Park başarısında kazanılan yıldız (1–3). Hasarsız + süre altında = 3.
int computeStars({
  required int damage,
  required double time,
  required double parTime,
}) {
  var s = 3;
  if (damage > 0) s -= 1;
  if (time > parTime) s -= 1;
  return s.clamp(1, 3);
}

// ===========================================================================
//  Prosedürel 150 bölüm. Her bölüm sıra sıra dolu bir otopark (tek boş yer
//  hedef) + bir zorluk modülü (kolon/duba/trafik/bariyer). Hedef duvarı her
//  bölümde döner (düz/geri/paralel çeşitliliği). Zorluk erken bölümlerden
//  itibaren artar; koridor koruması çözülebilirliği garanti eder.
//  Random(index) sabit → bölümler her açılışta aynı.
// ===========================================================================

const int levelCount = 150;

const _palette = [
  Color(0xFF546E7A),
  Color(0xFF7986CB),
  Color(0xFF8D6E63),
  Color(0xFF43A047),
  Color(0xFF00838F),
  Color(0xFFF9A825),
  Color(0xFF6D4C41),
  Color(0xFF5C6BC0),
  Color(0xFF78909C),
  Color(0xFFAD1457),
  Color(0xFFEC407A),
  Color(0xFF26A69A),
];

final Map<int, LevelDef> _cache = {};

/// [index] (0..149) için deterministik level üretir.
LevelDef levelAt(int index) => _cache.putIfAbsent(index, () => _build(index));

double _lerp(double a, double b, double t) => a + (b - a) * t;
Color _col(Random rng) => _palette[rng.nextInt(_palette.length)];

/// Nokta–doğru parçası uzaklığı (koridor koruması için).
double _distSeg(Vector2 p, Vector2 a, Vector2 b) {
  final ab = b - a;
  final len2 = ab.dot(ab);
  final t = len2 == 0 ? 0.0 : ((p - a).dot(ab) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).length;
}

/// Bir bölümün elle seçilmiş tasarım parametreleri.
class _Design {
  const _Design(this.wall, this.side, this.end, this.w, this.h, this.module,
      this.diff, this.par);
  final int wall; // 0 üst(düz) 1 alt(geri) 2 sol / 3 sağ (paralel)
  final double side; // spot yan boşluğu (küçük=dar)
  final double end; // spot uç boşluğu
  final double w, h; // arena
  final int module; // 4 yok · 0 kolon · 1 duba kapı · 2 trafik · 3 bariyer · 5 duba tarlası
  final double diff; // engel şiddeti 0..1
  final double par; // 3 yıldız süre eşiği (sn)
}

// === KAT 1 (Bölüm 1–30) — elle tasarlandı: kademeli zorluk + tam çeşitlilik ===
// (wall, side, end, w, h, module, diff, par)
const List<_Design> _kat1 = [
  _Design(0, 0.98, 1.30, 42, 30, 4, 0.0, 32), // 1 öğretici düz — geniş yer, ferah aisle
  _Design(0, 0.92, 1.18, 42, 30, 4, 0.0, 28), // 2 düz — hâlâ rahat
  _Design(1, 0.90, 1.15, 42, 30, 4, 0.0, 30), // 3 geri — geniş yer
  _Design(0, 0.72, 0.95, 42, 26, 0, 0.3, 22), // 4 düz + kolon
  _Design(2, 0.72, 1.00, 44, 26, 4, 0.0, 26), // 5 ilk paralel
  _Design(1, 0.70, 0.92, 42, 26, 0, 0.3, 24), // 6 geri + kolon
  _Design(3, 0.68, 0.95, 44, 26, 0, 0.4, 26), // 7 paralel + kolon
  _Design(0, 0.66, 0.88, 42, 26, 1, 0.4, 24), // 8 düz + duba kapıları
  _Design(1, 0.64, 0.88, 44, 26, 1, 0.4, 26), // 9 geri + dubalar
  _Design(2, 0.64, 0.90, 46, 27, 1, 0.5, 28), // 10 paralel + dubalar
  _Design(0, 0.62, 0.85, 42, 27, 5, 0.4, 24), // 11 düz + duba tarlası
  _Design(1, 0.60, 0.85, 44, 27, 0, 0.5, 25), // 12 geri + kolonlar
  _Design(0, 0.60, 0.82, 44, 28, 2, 0.2, 28), // 13 düz + hareketli araç
  _Design(1, 0.58, 0.82, 46, 28, 2, 0.2, 30), // 14 geri + trafik
  _Design(3, 0.58, 0.85, 46, 28, 1, 0.6, 28), // 15 paralel + dubalar
  _Design(0, 0.56, 0.80, 44, 28, 2, 0.4, 28), // 16 düz + trafik
  _Design(2, 0.56, 0.82, 48, 28, 5, 0.6, 28), // 17 paralel + duba tarlası
  _Design(1, 0.54, 0.80, 46, 28, 2, 0.4, 30), // 18 geri + trafik
  _Design(0, 0.54, 0.78, 44, 29, 3, 0.2, 32), // 19 düz + bariyer
  _Design(1, 0.52, 0.78, 46, 29, 1, 0.7, 30), // 20 geri + yoğun duba
  _Design(2, 0.52, 0.80, 48, 29, 2, 0.6, 32), // 21 paralel + 2 trafik
  _Design(0, 0.50, 0.76, 46, 29, 0, 0.6, 26), // 22 sıkışık düz + kolonlar
  _Design(1, 0.50, 0.76, 46, 30, 3, 0.3, 32), // 23 geri + bariyer
  _Design(3, 0.48, 0.78, 48, 30, 2, 0.6, 32), // 24 paralel + trafik
  _Design(0, 0.48, 0.74, 46, 30, 1, 0.8, 30), // 25 düz + slalom
  _Design(1, 0.46, 0.74, 48, 30, 2, 0.6, 32), // 26 geri + trafik
  _Design(2, 0.46, 0.76, 48, 31, 3, 0.4, 34), // 27 paralel + bariyer
  _Design(0, 0.44, 0.72, 46, 31, 5, 1.0, 30), // 28 yoğun duba tarlası
  _Design(1, 0.44, 0.72, 48, 31, 2, 0.7, 34), // 29 geri + sıkı trafik
  _Design(2, 0.42, 0.74, 50, 32, 3, 0.5, 36), // 30 FİNAL: paralel + bariyer
];

// === KAT 2–5 (Bölüm 31–150) — tasarlanmış müfredat ==========================
// Her kat kendi aracına (car_types) göre bir karaktere sahip. Zorluk kat içinde
// intro (temiz nefes) → tırmanış → final (bariyer) şeklinde biçimlenir; katlar
// arası da artar. Park tipi (wall) her bölümde döner. Modül programı katın
// temasına göre gitgide sert modüllere (trafik/bariyer) kayar. side/end darlığı
// sıkışır ama uzun/hantal araçlar için end payı korunur (girilebilirlik).

// Kat başına taban eğrisi (f=1..4 → Kat2..5):
// [sideA, sideB, endA, endB, wA, wGrow, hA, hGrow, diffA, diffB]
const List<List<double>> _floorCurve = [
  [0.48, 0.34, 0.74, 0.56, 44, 5, 28, 4, 0.45, 0.74], // Kat2 Sedan — sıkı başlar
  [0.42, 0.30, 0.66, 0.50, 47, 5, 30, 4, 0.58, 0.85], // Kat3 SUV — dönüşü zor
  [0.38, 0.27, 0.60, 0.46, 50, 6, 33, 4, 0.72, 0.92], // Kat4 Spor — hızlı/hassas
  [0.36, 0.25, 0.60, 0.46, 54, 8, 36, 5, 0.84, 1.00], // Kat5 Kamyonet — usta
];

// Kat temasına göre modül döngüsü (0 kolon·1 duba kapı·2 trafik·3 bariyer·
// 4 yok·5 duba tarlası).
const List<List<int>> _floorModules = [
  [0, 1, 5, 0, 2, 1, 5, 3], // Kat2: statik + duba, az trafik
  [1, 0, 2, 5, 3, 2, 1, 0], // Kat3: trafik girmeye başlar
  [2, 0, 3, 1, 2, 5, 3, 2], // Kat4: trafik/bariyer ağır
  [3, 2, 3, 1, 2, 0, 3, 2], // Kat5: zamanlama ustalığı
];

_Design _designFor(int index) {
  if (index < _kat1.length) return _kat1[index];
  final f = (index ~/ levelsPerCar).clamp(1, 4); // 1..4 → Kat2..5
  final localI = index % levelsPerCar; // kat içi bölüm 0..29
  final t = localI / (levelsPerCar - 1); // kat içi ilerleme 0..1
  final c = _floorCurve[f - 1];

  final side = _lerp(c[0], c[1], t);
  final end = _lerp(c[2], c[3], t);
  final w = c[4] + c[5] * t;
  final h = c[6] + c[7] * t;
  final diff = _lerp(c[8], c[9], t);

  // Park tipi rotasyonu — ardışık bölümler farklı yön/park stili.
  const order = [0, 2, 1, 3];
  final wall = order[(localI + f) % 4];

  // Modül: kat açılışı ve arada nefes temiz; final bariyer; arası kat teması.
  int module;
  if (localI == 0) {
    module = 4; // temiz intro
  } else if (localI == levelsPerCar - 1) {
    module = 3; // kat finali: bariyer
  } else if (localI % 12 == 0) {
    module = 4; // ara nefes
  } else {
    module = _floorModules[f - 1][localI % 8];
  }

  return _Design(wall, side, end, w, h, module, diff, 0);
}

LevelDef _build(int index) {
  final ct = carTypeFor(index);
  final rng = Random((index + 1) * 2654435761 & 0x7fffffff);
  final d = _designFor(index);
  final diff = d.diff;

  final w = d.w;
  final h = d.h < 27 ? 27.0 : d.h; // aisle'lar sürülebilir kalsın
  final halfW = w / 2, halfH = h / 2;

  // --- Düzen arketipi -------------------------------------------------------
  // Tekdüzeliği kırmak için her bölüm farklı bir sahne tipi kurar: yoğun lot,
  // ferah açık lot, paralel park (iki araç arası) veya duvarlı garaj. Arketip
  // sahneyi doldurur (cars/walls) ve hedef/başlangıç/opening/koridoru belirler.
  final s = _Scene();
  switch (_archFor(index)) {
    case _Arch.lot:
      _lotScene(s, index, ct, rng, d, w, h);
    case _Arch.parallel:
      _parallelScene(s, index, ct, rng, d, w, h);
    case _Arch.garage:
      _garageScene(s, index, ct, rng, d, w, h);
    case _Arch.city:
      _cityScene(s, index, ct, rng, d, w, h);
    case _Arch.angled:
      if (h >= 28) {
        _angledScene(s, index, ct, rng, d, w, h);
      } else {
        _lotScene(s, index, ct, rng, d, w, h);
      }
  }

  final cars = s.cars;
  final walls = s.walls;
  final tCenter = s.tCenter;
  final tAngle = s.tAngle;
  final spotW = s.sw;
  final spotD = s.sdp;
  final along = s.along;
  final start = s.start;
  final startAngle = s.startAngle;
  final hint = s.hint;
  final front = s.front;
  final gapFront = front;
  final latSign = index.isEven ? 1.0 : -1.0;

  // Statik engel aisle koridorundan/spottan uzak mı? (çözülebilirlik)
  final spotClear = max(spotW, spotD) * 0.5 + 1.6;
  bool clearStatic(Vector2 p) =>
      _distSeg(p, start, front) > 2.6 &&
      (p - tCenter).length > spotClear &&
      (p - front).length > 2.2 &&
      (p - start).length > 3.0;

  final cones = <ConeDef>[...s.cones]; // arketibin engelleri (sokak yol çalışması)
  final movers = <MovingCarDef>[...s.movers]; // arketibin dolaşan AI'ları
  final barriers = <BarrierDef>[];

  // --- Zorluk modülü ---------------------------------------------------------
  // Her bölüm tek bir engel tipi taşır (d.module). Yerleştirme koridoru/spotu
  // korur (statikler clearStatic'ten geçer); hareketli engeller oyuncunun
  // spawn'ından uzak uçtan başlar → çözülebilir, sıkışmasız.
  final carPositions = [for (final c in cars) c.position];
  bool inArena(Vector2 p) =>
      p.x.abs() < halfW - 1.2 && p.y.abs() < halfH - 1.2;

  // Aisle (spawn ↔ gap ekseni) boyunca kullanılabilir yarı-uzunluk.
  final aisleHalf = (along.x.abs() > 0.5 ? halfW : halfH) - 3.0;
  Vector2 clampArena(Vector2 p) => Vector2(
        p.x.clamp(-halfW + 1.5, halfW - 1.5),
        p.y.clamp(-halfH + 1.5, halfH - 1.5),
      );

  // Güvenli boşluklara dağınık duba serpen yardımcı (duba tarlası / yedek).
  void scatterCones(int count) {
    var placed = 0, tries = 0;
    while (placed < count && tries < count * 14) {
      tries++;
      final p = Vector2(
        (rng.nextDouble() - 0.5) * (w - 6),
        (rng.nextDouble() - 0.5) * (h - 6),
      );
      if (clearStatic(p) &&
          _farFrom(p, [for (final c in cones) c.position], 1.5)) {
        cones.add(ConeDef(p));
        placed++;
      }
    }
  }

  // Yoğun şehir (ışık+trafik+yaya) kendi zorluğunu taşır → modül atlanır.
  // Sakin sokak (paralel) ve lot/garaj/açılı bölümler modülünü alır.
  final busyCity = s.city?.hasSignal ?? false;
  if (!busyCity) {
    switch (d.module) {
    case 0: // KOLON — statik dikmeler (çarparsan hasar; etrafından dolan)
      final k = 2 + (diff * 3).round();
      var placed = 0, tries = 0;
      while (placed < k && tries < k * 20) {
        tries++;
        final p = Vector2(
          (rng.nextDouble() - 0.5) * (w - 8),
          (rng.nextDouble() - 0.5) * (h - 8),
        );
        if (clearStatic(p) &&
            _farFrom(p, [for (final wd in walls) wd.center], 3.5)) {
          walls.add(WallDef(p, Vector2(1.0, 1.0)));
          placed++;
        }
      }

    case 1: // DUBA KAPISI — koridorun ortasında geçit; araba-eni + pay boşluk
      final cd = front - start;
      final corridorDir = cd.length > 1e-3 ? cd.normalized() : along.clone();
      final gateNormal = Vector2(-corridorDir.y, corridorDir.x);
      final gateCenter = start + cd * 0.5;
      final gap = ct.width + 1.5; // geçilebilir aralık (biraz daha dar)
      final perSide = 2 + (diff * 2.0).round();
      for (final sgn in const [1.0, -1.0]) {
        for (var i = 0; i < perSide; i++) {
          final off = gap / 2 + 0.35 + i * 0.75;
          final p = gateCenter + gateNormal * (sgn * off);
          if (inArena(p) && _farFrom(p, carPositions, 1.2)) {
            cones.add(ConeDef(p));
          }
        }
      }

    case 2: // TRAFİK — aisle boyunca gidip gelen araç; uzak uçtan başlar
      final far = clampArena(gapFront - along * (latSign * aisleHalf));
      final near = clampArena(gapFront + along * (latSign * aisleHalf));
      final speed = _lerp(2.2, 4.2, diff);
      movers.add(MovingCarDef(
        path: [far, near],
        speed: speed,
        color: _col(rng),
      ));

    case 3: // BARİYER — aisle'ı süpüren şeritli pano; uzak uçtan başlar
      final far = clampArena(gapFront - along * (latSign * (aisleHalf - 0.5)));
      final near = clampArena(gapFront + along * (latSign * (aisleHalf - 0.5)));
      final sz = along.x.abs() > 0.5
          ? Vector2(0.7, ct.width + 1.0)
          : Vector2(ct.width + 1.0, 0.7);
      barriers.add(BarrierDef.slide(
        from: far,
        to: near,
        size: sz,
        speed: _lerp(1.6, 3.0, diff),
      ));

    case 5: // DUBA TARLASI — yoğun dağınık duba
      scatterCones(3 + (diff * 14).round());

    default: // 4 (yok) — nefes bölümü; öğreticide tertemiz
      if (diff > 0.1) scatterCones(1 + (diff * 3).round());
    }

    // "Az boşluk, zor oyun": öğretici sonrası her bölümün aisle'ına taban
    // engel serp (koridor/hedef clearStatic ile korunur → çözülebilir).
    if (index >= 3) scatterCones(2 + (diff * 5).round());
  }

  // Coin'ler: açık alanlara serpilir (engel/hedef/araç uzağı). Kimi yol üstünde
  // (kolay), kimi kenarda (risk/ödül). Araç üstünden geçince toplanır.
  final coins = <CoinDef>[];
  final allObstacles = <Vector2>[
    for (final c in cars) c.position,
    for (final c in cones) c.position,
    for (final wd in walls) wd.center,
  ];
  // Sokak/şehir bölümlerinde coin'ler yalnız YOL bandına (bina/kaldırım dışı).
  final road = s.city;
  final coinYc = road != null ? road.roadCenter.y : 0.0;
  final coinYh = road != null ? road.roadSize.y / 2 - 1.2 : (h - 5) / 2;
  final coinN = 3;
  var coinPlaced = 0, coinTries = 0;
  while (coinPlaced < coinN && coinTries < coinN * 30) {
    coinTries++;
    final p = Vector2(
      (rng.nextDouble() - 0.5) * (w - 5),
      coinYc + (rng.nextDouble() - 0.5) * 2 * coinYh,
    );
    if ((p - tCenter).length > spotD * 0.5 + 1.0 &&
        _farFrom(p, allObstacles, 1.6) &&
        _farFrom(p, [for (final c in coins) c.position], 3.0)) {
      coins.add(CoinDef(p));
      coinPlaced++;
    }
  }

  // Elle tasarlanan bölümlerde (Kat1) süre elle; prosedürelde araç tier'ı +
  // zorluk + engellerle ARTAN 3-yıldız eşiği (büyük/hantal araç = daha çok pay).
  final parTime = index < _kat1.length
      ? d.par
      : (20 +
              carTierFor(index) * 4 +
              diff * 4 +
              cones.length * 0.3 +
              movers.length * 4 +
              barriers.length * 4 +
              walls.length * 0.6)
          .clamp(16, 60)
          .toDouble();

  return LevelDef(
    name: 'Level ${index + 1}',
    hint: hint,
    arena: Vector2(w, h),
    carStart: start,
    carStartAngle: startAngle,
    spot: SpotDef(tCenter, angle: tAngle, width: spotW, depth: spotD),
    walls: walls,
    parkedCars: cars,
    cones: cones,
    movingCars: movers,
    barriers: barriers,
    bays: s.bays,
    coins: coins,
    env: s.city != null ? LevelEnv.city : LevelEnv.lot,
    city: s.city,
    aiCarSize: Vector2(ct.width, ct.length),
    theme: _themeFor(index),
    parTime: parTime,
  );
}

bool _farFrom(Vector2 p, List<Vector2> pts, double r) {
  for (final q in pts) {
    if ((p - q).length < r) return false;
  }
  return true;
}

// ===========================================================================
//  Düzen arketipleri — tekdüzeliği kırar. Her sahne fonksiyonu [_Scene]'i
//  doldurur: park araçları/duvarlar + hedef (tCenter/tAngle/sw/sdp) +
//  başlangıç (start/startAngle) + yaklaşım ekseni (opening/along/front).
// ===========================================================================

enum _Arch { lot, parallel, garage, city, angled }

/// Bir arketip sahnesinin çıktısı (mutable — sahne fonksiyonu doldurur).
class _Scene {
  final cars = <ParkedCarDef>[];
  final walls = <WallDef>[];
  final bays = <BayDef>[]; // boş işaretli park yerleri (okunabilirlik)
  final movers = <MovingCarDef>[]; // arketibin eklediği dolaşan AI araçlar
  final cones = <ConeDef>[]; // arketibin eklediği engeller (yol çalışması vb.)
  late Vector2 tCenter; // hedef merkez
  double tAngle = 0; // hedef açısı
  late double sw; // SpotDef genişlik (yerel x)
  late double sdp; // SpotDef derinlik (yerel y)
  late Vector2 opening; // spottan aisle'a birim yön
  late Vector2 along; // aisle boyu birim yön (opening'e dik)
  late Vector2 front; // spotun önündeki yaklaşım noktası
  late Vector2 start; // oyuncu doğuş noktası
  double startAngle = 0;
  late String hint;
  CityDef? city; // şehir ortamı verisi (yalnız city arketipinde)
}

/// Bölüme göre arketip seçimi. Kat bazlı ortam: Kat 3 (SUV, 61–90) tümüyle
/// şehir/cadde dünyası; diğerleri otopark arketip karışımı. İlk 3 bölüm
/// öğretici lot.
_Arch _archFor(int index) {
  if (index < 3) return _Arch.lot;
  if (index >= 60 && index < 90) return _Arch.city; // Kat 3 — tümüyle şehir
  // Hash tabanlı seçim (periyodik döngü değil) — ardışık tekrarsız.
  // Kat 5 (120+) havuzuna şehir de girer → usta katında büyük şehir hissi.
  const opts = [_Arch.lot, _Arch.lot, _Arch.parallel, _Arch.garage, _Arch.angled];
  const optsCity = [
    _Arch.lot, _Arch.parallel, _Arch.garage, _Arch.angled, _Arch.city, _Arch.city
  ];
  final pool = index >= 120 ? optsCity : opts;
  int hash(int i) => ((i + 1) * 2654435761 ^ (i << 13)) & 0x7fffffff;
  var pick = pool[hash(index) % pool.length];
  if (index > 3) {
    final prev = pool[hash(index - 1) % pool.length];
    if (pick == prev) pick = pool[(hash(index) ~/ pool.length + 1) % pool.length];
  }
  return pick;
}

Vector2 _clampArenaP(Vector2 p, double halfW, double halfH) => Vector2(
      p.x.clamp(-halfW + 2.5, halfW - 2.5),
      p.y.clamp(-halfH + 2.5, halfH - 2.5),
    );

/// atan2 tabanlı: [dir] yönüne bakan araç açısı (ileri = yerel (0,-1)).
double _headingAngle(Vector2 dir) => atan2(dir.x, -dir.y);

/// Bir dik park sırası: merkez-y, park açısı, ve manevra için kullanılan
/// komşu sürüş şeridinin y'si.
class _BayRow {
  _BayRow(this.yc, this.angle, this.aisleY);
  final double yc;
  final double angle;
  final double aisleY;
}

/// ARKETİP: GERÇEK OTOPARK — yatay geniş sürüş şeritleri, dik park cepleri
/// (çoğu BOŞ işaretli, birkaçı dolu), net tek hedef. Parking Mania tarzı:
/// oyuncu şeritte sürüp hedefe manevra yapar. Araba duvarı YOK.
void _lotScene(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h) {
  final halfW = w / 2, halfH = h / 2;
  final bayW = ct.width + 2 * d.side;
  final bayD = ct.length + 2 * d.end;
  const margin = 0.8;
  final tutorial = index < 3;
  // Dolu ama okunabilir: öğretici ferah, gerisi yoğun (çoğu cep dolu).
  final fillRatio =
      tutorial ? 0.30 : _lerp(0.62, 0.94, d.diff).clamp(0.0, 0.96).toDouble();

  // Sıra düzeni: öğretici/çok küçük tek şerit; gerisi iki şerit + dolu ada.
  final rows = <_BayRow>[];
  final aisleYs = <double>[];
  final topYc = -halfH + margin + bayD / 2;
  final botYc = halfH - margin - bayD / 2;
  if (tutorial || h < 29) {
    final aisleY = (topYc + botYc) / 2;
    aisleYs.add(aisleY);
    rows.add(_BayRow(topYc, 0, aisleY)); // üst sıra, şerit altta
    rows.add(_BayRow(botYc, pi, aisleY)); // alt sıra, şerit üstte
  } else {
    final upYc = -bayD / 2 - 0.1; // ada üst yarısı
    final dnYc = bayD / 2 + 0.1; // ada alt yarısı
    final aisle1 = (topYc + bayD / 2 + upYc - bayD / 2) / 2;
    final aisle2 = (dnYc + bayD / 2 + botYc - bayD / 2) / 2;
    aisleYs..add(aisle1)..add(aisle2);
    // Açı, komşu şeride bakacak şekilde: şerit üstteyse pi (burun aşağı), alttaysa 0.
    rows.add(_BayRow(topYc, 0, aisle1)); // şerit altta (aisle1) → burun yukarı
    rows.add(_BayRow(upYc, pi, aisle1)); // şerit üstte → burun aşağı
    rows.add(_BayRow(dnYc, 0, aisle2)); // şerit altta → burun yukarı
    rows.add(_BayRow(botYc, pi, aisle2)); // şerit üstte → burun aşağı
  }

  final bayPitch = bayW + 0.25;
  final n = ((w - 2 * margin - 1.5) / bayPitch).floor().clamp(3, 60);
  final startX = -(n - 1) * bayPitch / 2;

  // Hedef: bir sıra + kenar olmayan bir cep
  final trow = rows[rng.nextInt(rows.length)];
  final tIdx = 1 + rng.nextInt(n - 2);
  final tX = startX + tIdx * bayPitch;

  for (final r in rows) {
    for (var i = 0; i < n; i++) {
      final x = startX + i * bayPitch;
      final center = Vector2(x, r.yc);
      if (identical(r, trow) && i == tIdx) continue; // hedef ayrı
      final neighborOfTarget =
          identical(r, trow) && (i == tIdx - 1 || i == tIdx + 1);
      // Öğretici hariç hedef komşuları DOLU → sıkı park (zor)
      final forceCar = neighborOfTarget && !tutorial;
      final keepEmpty = neighborOfTarget && tutorial;
      if (forceCar || (!keepEmpty && rng.nextDouble() < fillRatio)) {
        s.cars.add(ParkedCarDef(center, angle: r.angle, color: _col(rng)));
      } else {
        s.bays.add(BayDef(center, angle: r.angle, width: bayW, depth: bayD));
      }
    }
  }

  s.tCenter = Vector2(tX, trow.yc);
  s.tAngle = trow.angle;
  s.sw = bayW;
  s.sdp = bayD;
  s.opening = Vector2(0, trow.aisleY > trow.yc ? 1 : -1);
  s.along = Vector2(1, 0);
  s.hint = 'Park in the empty spot';
  s.front = s.tCenter + s.opening * (bayD / 2 + 1.6);

  // Başlangıç: hedefin şeridinde, birkaç cep yanda; şerit boyunca hedefe bakar.
  final latSign = index.isEven ? 1.0 : -1.0;
  final offset = bayPitch * (2 + rng.nextInt(3));
  s.start = _clampArenaP(
      Vector2(tX + latSign * offset, trow.aisleY), halfW, halfH);
  s.startAngle = _headingAngle(Vector2(-latSign, 0));

  // Dolaşan AI: hedef dışındaki şeritte gidip gelen bir araç (canlılık + risk).
  if (!tutorial && aisleYs.length >= 2) {
    final other = aisleYs.firstWhere((y) => (y - trow.aisleY).abs() > 1.0,
        orElse: () => aisleYs.first);
    if ((other - trow.aisleY).abs() > 1.0) {
      s.movers.add(MovingCarDef(
        path: [Vector2(-halfW + 2.5, other), Vector2(halfW - 2.5, other)],
        speed: _lerp(2.6, 4.0, d.diff),
        color: _col(rng),
      ));
    }
  }
}

/// ARKETİP: AÇILI PARK — bays diagonal (~34°). Oyuncu şeritten gelip açıyla
/// burun sokar. Klasik dik park'tan farklı manevra (çeşitlilik).
void _angledScene(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h) {
  final halfW = w / 2, halfH = h / 2;
  final bayW = ct.width + 2 * d.side;
  final bayD = ct.length + 2 * d.end;
  final slant = 0.6 * (index.isEven ? 1.0 : -1.0);
  final cs = cos(slant).abs(), sn = sin(slant).abs();
  final yHalf = bayD / 2 * cs + bayW / 2 * sn; // açılı aracın y yarı-boyu
  final pitch = (bayW + 0.4) / cs; // x ekseninde çakışmasız aralık
  final fillRatio = _lerp(0.45, 0.85, d.diff);

  final topRowY = -halfH + 0.8 + yHalf;
  final botRowY = halfH - 0.8 - yHalf;
  final n = ((w - 3) / pitch).floor().clamp(3, 40);
  final startX = -(n - 1) * pitch / 2;
  final tIdx = 1 + rng.nextInt(n - 2);
  final tX = startX + tIdx * pitch;

  // Üst sıra: hedef boşluklu açılı bays; alt sıra: çerçeve
  for (final rowY in [topRowY, botRowY]) {
    final isTargetRow = rowY == topRowY;
    for (var i = 0; i < n; i++) {
      final c = Vector2(startX + i * pitch, rowY);
      if (isTargetRow && i == tIdx) continue;
      final neigh = isTargetRow && (i == tIdx - 1 || i == tIdx + 1);
      if (neigh || rng.nextDouble() < fillRatio) {
        s.cars.add(ParkedCarDef(c, angle: slant, color: _col(rng)));
      } else {
        s.bays.add(BayDef(c, angle: slant, width: bayW, depth: bayD));
      }
    }
  }

  s.tCenter = Vector2(tX, topRowY);
  s.tAngle = slant;
  s.sw = bayW;
  s.sdp = bayD;
  // Bay ağzı (aşağı, şeride doğru) — aracın arkası yönü
  s.opening = Vector2(-sin(slant), cos(slant));
  s.along = Vector2(1, 0); // şerit yatay
  s.front = s.tCenter + s.opening * (bayD / 2 + 2.5);
  s.hint = 'Park in the angled spot';
  // Başlangıç: şerit ortasında, hedeften yatay ofsetli (sıralardan uzak)
  final aisleY = (topRowY + botRowY) / 2;
  final latSign = index.isEven ? 1.0 : -1.0;
  s.start = _clampArenaP(
      Vector2(tX + latSign * (bayW + 6.0), aisleY), halfW, halfH);
  s.startAngle = slant; // manevrayı kolaylaştırmak için ön-hizalı
}

/// ARKETİP: paralel park — sakin sokak (yol + binalar + iki kaldırım), üstte
/// hedef boşluk. Trafik ışığı/akan trafik/yaya YOK (şehirden farkı bu).
void _parallelScene(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h) {
  _buildStreet(s, index, ct, rng, d, w, h, busy: false);
}

/// ARKETİP: garaj — hedef üç duvarla çevrili bir bölme; önü açık. Oyuncu
/// açık lot'tan gelip garaja girer.
void _garageScene(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h) {
  final halfW = w / 2, halfH = h / 2;
  final bayW = ct.width + 2 * max(d.side, 0.35);
  final depth = ct.length + 2 * max(d.end, 0.55);
  final top = d.wall != 1; // garajlar üstte (approach aşağıdan) ya da altta
  final backY = top ? -halfH + 0.3 : halfH - 0.3;
  final mouth = top ? 1.0 : -1.0; // ağız yönü (+y aşağı / -y yukarı)
  final bayAngle = top ? 0.0 : pi; // araç garaja burun içeri
  s.opening = Vector2(0, mouth);
  s.along = Vector2(1, 0);

  const t = 0.5; // duvar kalınlığı
  final blockPitch = bayW + t;
  final nG = ((w - 2) / blockPitch).floor().clamp(3, 10);
  final blockStart = -(nG - 1) * blockPitch / 2;
  final centerY = backY + mouth * (depth / 2 + 0.3);

  // Garajlar arası + kenar bölme duvarları
  for (var g = 0; g <= nG; g++) {
    final x = blockStart - blockPitch / 2 + g * blockPitch;
    s.walls.add(WallDef(Vector2(x, centerY), Vector2(t, depth)));
  }
  // Arka duvar
  s.walls.add(WallDef(
      Vector2(0, backY - mouth * t / 2), Vector2(nG * blockPitch + t, t)));

  // Hedef garaj + diğerleri (bazısı araçlı, bazısı boş)
  final tGi = 1 + rng.nextInt(nG - 2);
  for (var g = 0; g < nG; g++) {
    if (g == tGi) continue;
    final c = Vector2(blockStart + g * blockPitch, centerY);
    if (rng.nextDouble() < 0.45) {
      s.cars.add(ParkedCarDef(c, angle: bayAngle, color: _col(rng)));
    } else {
      s.bays.add(BayDef(c, angle: bayAngle, width: bayW, depth: depth));
    }
  }

  s.tCenter = Vector2(blockStart + tGi * blockPitch, centerY);
  s.tAngle = bayAngle;
  s.sw = bayW;
  s.sdp = depth;
  s.front = s.tCenter + s.opening * (depth / 2 + 2.2);
  s.hint = 'Park in the garage';

  // Karşı sıra (açık lotun diğer ucu): birkaç işaretli boş yer + araç
  final frontRowY = top ? (halfH - 0.8 - depth / 2) : (-halfH + 0.8 + depth / 2);
  final frontAngle = top ? pi : 0.0;
  final fpitch = bayW + 0.25;
  final fn = ((w - 2) / fpitch).floor().clamp(3, 20);
  final fs = -(fn - 1) * fpitch / 2;
  for (var i = 0; i < fn; i++) {
    final c = Vector2(fs + i * fpitch, frontRowY);
    if (rng.nextDouble() < 0.4) {
      s.cars.add(ParkedCarDef(c, angle: frontAngle, color: _col(rng)));
    } else {
      s.bays.add(BayDef(c, angle: frontAngle, width: bayW, depth: depth));
    }
  }

  // Başlangıç: açık lotta, hedefin biraz yanında, garaja bakar
  final latSign = index.isEven ? 1.0 : -1.0;
  final approachY = centerY + mouth * (depth / 2 + 4.5);
  s.start = _clampArenaP(
      Vector2(s.tCenter.x + latSign * (bayW + 3.0), approachY), halfW, halfH);
  s.startAngle = _headingAngle(s.opening * (-1.0)); // garaja bakar
}

/// ARKETİP: ŞEHİR/CADDE — Kat 3, yaya geçidi + trafik ışığı + akan trafik +
/// yaya (busy). Paralel arketip aynı sokağı sakin kullanır (busy: false).
void _cityScene(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h) {
  _buildStreet(s, index, ct, rng, d, w, h, busy: true);
}

/// Ortak sokak kurucu: makul genişlikte yol (kaldırımlarda hedef boşluklu
/// paralel park), yolu çerçeveleyen binalar. [busy] ise trafik ışığı + ışığa
/// uyan araç + yaya geçidinden geçen yaya ekler.
void _buildStreet(
    _Scene s, int index, CarType ct, Random rng, _Design d, double w, double h,
    {required bool busy}) {
  final halfW = w / 2, halfH = h / 2;
  final aiW = ct.width, aiL = ct.length; // AI araçlar oyuncuyla aynı boyut
  // Sıkı paralel: yola bakan pay ve ön/arka boşluk kata göre daralır (zor).
  // Paralel park zaten zor manevra → ön/arka boşluk lot'tan belirgin daha dar.
  final across = ct.width + 2 * max(d.side, 0.34); // yola bakan (dar)
  final along = ct.length + 2 * max(d.end - 0.22, 0.40); // hedef boşluk (sıkı)
  const curbAngle = pi / 2; // paralel araçlar (uzun eksen x boyunca)

  // Makul genişlikte yol (arena çok yüksekse binalar kalanı doldurur)
  final roadHalf = min(across / 2 + 5.5, halfH - 3.0);
  final topCurbY = -(roadHalf + aiW / 2);
  final botCurbY = roadHalf + aiW / 2;

  final pitch = aiL + 0.6;
  // Komşuları biraz uzağa koy → boşluk = hedef + ~1.7m manevra payı (adil paralel)
  final neighHalf = along / 2 + aiL / 2 + 0.85;
  final span = halfW - 2.5;
  final gapX = (rng.nextDouble() * 2 - 1) * ((span - neighHalf - 2) * 0.5);

  // Üst kaldırım: hedef boşluklu paralel dizi
  for (var x = gapX + neighHalf; x <= span; x += pitch) {
    s.cars.add(ParkedCarDef(Vector2(x, topCurbY), angle: curbAngle, color: _col(rng)));
  }
  for (var x = gapX - neighHalf; x >= -span; x -= pitch) {
    s.cars.add(ParkedCarDef(Vector2(x, topCurbY), angle: curbAngle, color: _col(rng)));
  }
  // Alt kaldırım: çoğu dolu, aralarda birkaç boş işaret
  for (var x = -span; x <= span; x += pitch) {
    if (rng.nextDouble() < 0.82) {
      s.cars.add(ParkedCarDef(Vector2(x, botCurbY), angle: curbAngle, color: _col(rng)));
    } else {
      s.bays.add(BayDef(Vector2(x, botCurbY), angle: curbAngle, width: across, depth: along));
    }
  }

  s.tCenter = Vector2(gapX, topCurbY);
  s.tAngle = curbAngle;
  s.sw = across;
  s.sdp = along;
  s.opening = Vector2(0, 1); // spottan yola (aşağı)
  s.along = Vector2(1, 0);
  s.front = s.tCenter + s.opening * (across / 2 + 2.2);
  s.hint = busy
      ? 'Parallel park — watch traffic and pedestrians!'
      : 'Parallel park on the street';

  final latSign = index.isEven ? 1.0 : -1.0;
  s.start = _clampArenaP(
      s.front + s.along * (latSign * (along / 2 + 5.0)), halfW, halfH);
  s.startAngle = _headingAngle(s.along * (-latSign));

  // Yol çalışması dubaları — park alanına yakın weave; koridor/hedef açık kalır.
  final nCones = 2 + (d.diff * 6).round();
  final bandTop = topCurbY + aiW * 0.7;
  final bandBot = min(s.front.y + aiL * 0.8, botCurbY - aiW * 1.5);
  var placed = 0, tries = 0;
  while (placed < nCones && tries < nCones * 25 && bandBot > bandTop) {
    tries++;
    final p = Vector2(
      (rng.nextDouble() * 2 - 1) * (halfW - 2),
      bandTop + rng.nextDouble() * (bandBot - bandTop),
    );
    if (_distSeg(p, s.start, s.front) > 2.6 &&
        _distSeg(p, s.front, s.tCenter) > 2.2 &&
        (p - s.start).length > 3.5 &&
        (p - s.tCenter).length > across &&
        _farFrom(p, [for (final c in s.cones) c.position], 1.4)) {
      s.cones.add(ConeDef(p));
      placed++;
    }
  }

  // Binalar — yolu çerçeveler, kaldırım ötesini doldurur (boş harita olmasın)
  final bColors = _themeFor(index).buildings;
  final buildings = <BuildingDef>[];
  final topInner = topCurbY - aiW / 2 - 0.6;
  final botInner = botCurbY + aiW / 2 + 0.6;
  final topBandH = topInner - (-halfH + 0.4);
  final botBandH = (halfH - 0.4) - botInner;
  var bi = 0;
  for (var bx = -halfW + 3.0; bx < halfW - 2.0; bx += 6.6) {
    final wBld = 5.4 + rng.nextDouble() * 0.8;
    if (topBandH > 1.4) {
      final hB = topBandH * (0.7 + rng.nextDouble() * 0.3);
      buildings.add(BuildingDef(
          center: Vector2(bx, -halfH + 0.4 + hB / 2),
          size: Vector2(wBld, hB),
          color: bColors[bi++ % bColors.length]));
    }
    if (botBandH > 1.4) {
      final hB = botBandH * (0.7 + rng.nextDouble() * 0.3);
      buildings.add(BuildingDef(
          center: Vector2(bx + 3.3, halfH - 0.4 - hB / 2),
          size: Vector2(wBld, hB),
          color: bColors[bi++ % bColors.length]));
    }
  }

  // Trafik/ışık/yaya (yalnız busy)
  final crosswalkX = (gapX + (gapX >= 0 ? -1 : 1) * 9.0)
      .clamp(-span + 2, span - 2)
      .toDouble();
  final cars = <CityCarDef>[];
  final peds = <PedestrianDef>[];
  if (busy) {
    final aiSize = Vector2(aiW, aiL);
    final lane1 = min(s.front.y + 2.4, botCurbY - aiW - 0.5); // sağa akan
    final lane2 = min(lane1 + aiW + 0.6, botCurbY - aiW * 0.5); // sola akan
    cars.add(CityCarDef(
      from: Vector2(-halfW + 1, lane1),
      to: Vector2(halfW - 1, lane1),
      stopX: crosswalkX - 1.9,
      speed: _lerp(2.8, 4.0, d.diff),
      color: _palette[rng.nextInt(_palette.length)],
      size: aiSize,
    ));
    cars.add(CityCarDef(
      from: Vector2(halfW - 1, lane2),
      to: Vector2(-halfW + 1, lane2),
      stopX: crosswalkX + 1.9,
      speed: _lerp(2.6, 3.8, d.diff),
      color: _palette[rng.nextInt(_palette.length)],
      size: aiSize,
    ));
    // İki yaya farklı zebra şeridinde (üst üste binmesin)
    peds.add(PedestrianDef(
      a: Vector2(crosswalkX - 0.5, botCurbY + 1.4),
      b: Vector2(crosswalkX - 0.5, topCurbY - 1.4),
      speed: _lerp(1.1, 1.6, d.diff),
    ));
    peds.add(PedestrianDef(
      a: Vector2(crosswalkX + 0.5, topCurbY - 1.4),
      b: Vector2(crosswalkX + 0.5, botCurbY + 1.4),
      speed: 1.3,
    ));
  }

  s.city = CityDef(
    roadCenter: Vector2(0, (topCurbY + botCurbY) / 2),
    roadSize: Vector2(w - 1, botCurbY - topCurbY),
    crosswalkX: crosswalkX,
    lightPos: Vector2(crosswalkX - 2.4, topCurbY - 1.0),
    cars: cars,
    peds: peds,
    buildings: buildings,
    hasSignal: busy,
    hasCrosswalk: busy,
  );
}
