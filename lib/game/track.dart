import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import 'car.dart';
import 'city.dart';
import 'level.dart';
import 'parking_game.dart';

/// Bir levelden üretilen tüm bileşenler ve reset için dinamik referanslar.
class BuiltLevel {
  BuiltLevel({
    required this.components,
    required this.spot,
    required this.cones,
    required this.movingCars,
    required this.barriers,
    this.coins = const [],
    this.cityCars = const [],
    this.pedestrians = const [],
    this.signal,
  });

  /// Dünyaya eklenecek her şey (asfalt, spot, duvarlar, engeller).
  final List<Component> components;
  final ParkingSpot spot;
  final List<Cone> cones;
  final List<MovingCar> movingCars;
  final List<MovingBarrier> barriers;
  final List<Coin> coins;
  final List<CityCar> cityCars;
  final List<Pedestrian> pedestrians;
  final CitySignal? signal;
}

/// [level] tanımından tüm sahne bileşenlerini üretir. Sınır duvarları
/// arena boyutundan otomatik oluşturulur.
BuiltLevel buildLevel(LevelDef level) {
  final w = level.arena.x;
  final h = level.arena.y;
  final hw = w / 2;
  final hh = h / 2;

  final spot = ParkingSpot(
    center: level.spot.center.clone(),
    spotWidth: level.spot.width,
    spotDepth: level.spot.depth,
    angle: level.spot.angle,
  );
  final aw = level.aiCarSize.x, al = level.aiCarSize.y;
  final cones = [for (final c in level.cones) Cone(c.position.clone())];
  final coins = [for (final c in level.coins) Coin(c.position.clone())];
  final movingCars = [
    for (final m in level.movingCars) MovingCar(m, carWidth: aw, carLength: al)
  ];
  final barriers = [for (final b in level.barriers) MovingBarrier(b)];

  // Şehir ortamı bileşenleri (yalnız city bölümlerinde)
  final city = level.city;
  final signal = city != null ? CitySignal() : null;
  final cityCars =
      city != null ? [for (final cd in city.cars) CityCar(cd, signal!)] : <CityCar>[];
  final pedestrians = city != null
      ? [for (final pd in city.peds) Pedestrian(pd, signal!)]
      : <Pedestrian>[];

  final components = <Component>[
    AsphaltDetail(level.arena.clone(), theme: level.theme),
    // Şehir: yol/kaldırım/geçit zemini (asfaltın üstünde, araçların altında)
    if (city != null) RoadDetail(city),
    // Boş işaretli park yerleri (park çizgileri) — okunabilirlik
    if (level.bays.isNotEmpty) BayMarks(level.bays),
    // Sınır duvarları
    Wall(Vector2(0, -hh - 0.5), Vector2(w + 2, 1)),
    Wall(Vector2(0, hh + 0.5), Vector2(w + 2, 1)),
    Wall(Vector2(-hw - 0.5, 0), Vector2(1, h + 2)),
    Wall(Vector2(hw + 0.5, 0), Vector2(1, h + 2)),
    // Level'e özel duvarlar/kolonlar
    for (final wd in level.walls) Wall(wd.center.clone(), wd.size.clone()),
    if (city != null)
      for (final bd in city.buildings) Building(bd),
    spot,
    for (final pc in level.parkedCars)
      ParkedCar(
          position: pc.position.clone(),
          angle: pc.angle,
          color: pc.color,
          carWidth: aw,
          carLength: al),
    ...cones,
    ...coins,
    ...movingCars,
    ...barriers,
    ...cityCars,
    ...pedestrians,
    if (city != null && signal != null && city.hasSignal)
      TrafficLight(signal, city.lightPos.clone()),
  ];

  return BuiltLevel(
    components: components,
    spot: spot,
    cones: cones,
    movingCars: movingCars,
    barriers: barriers,
    coins: coins,
    cityCars: cityCars,
    pedestrians: pedestrians,
    signal: signal,
  );
}

/// Boş işaretli park yerleri — zemine park çizgisi çizer (U şekli, ağız açık).
/// Salt görsel; sürülebilir alanı okunur kılar (Parking Mania tarzı).
class BayMarks extends Component {
  BayMarks(this.bays);
  final List<BayDef> bays;

  @override
  void render(Canvas canvas) {
    final line = Paint()
      ..color = const Color(0x38FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.1
      ..strokeCap = StrokeCap.round;
    for (final b in bays) {
      canvas.save();
      canvas.translate(b.center.x, b.center.y);
      canvas.rotate(b.angle);
      final hw = b.width / 2, hd = b.depth / 2;
      // U şekli: iki yan + arka (ağız, sürüş yönüne açık = yerel +y)
      final path = Path()
        ..moveTo(-hw, hd)
        ..lineTo(-hw, -hd)
        ..lineTo(hw, -hd)
        ..lineTo(hw, hd);
      canvas.drawPath(path, line);
      canvas.restore();
    }
  }
}

/// Statik dikdörtgen engel (duvar, kolon).
class Wall extends BodyComponent {
  Wall(this.centerPos, this.boxSize);

  final Vector2 centerPos;
  final Vector2 boxSize;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(position: centerPos, userData: this));
    final shape = PolygonShape()..setAsBoxXY(boxSize.x / 2, boxSize.y / 2);
    b.createFixture(FixtureDef(shape, friction: 0.6));
    return b;
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: boxSize.x,
      height: boxSize.y,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(0.15)),
      Paint()..color = const Color(0xFF455A64),
    );
    final isPillar = boxSize.x <= 1.5 && boxSize.y <= 1.5;
    if (isPillar) {
      // Sarı-siyah ikaz şeritleri
      canvas.save();
      canvas.clipRRect(
          RRect.fromRectAndRadius(rect.deflate(0.08), const Radius.circular(0.1)));
      canvas.drawRect(rect, Paint()..color = const Color(0xFFC9A227));
      final stripe = Paint()
        ..color = const Color(0xFF1E2126)
        ..strokeWidth = 0.22;
      final d = boxSize.x + boxSize.y;
      for (var s = -d; s <= d; s += 0.44) {
        canvas.drawLine(
            Offset(s - d / 2, boxSize.y / 2 + 0.2),
            Offset(s + d / 2, -boxSize.y / 2 - 0.2),
            stripe);
      }
      canvas.restore();
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            rect.deflate(0.12), const Radius.circular(0.10)),
        Paint()..color = const Color(0xFF546E7A),
      );
    }
  }
}

/// Asfalt dokusu: aşınma lekeleri, çatlaklar, rögar kapakları ve vinyet.
/// Arena boyutuna göre ölçeklenir. Salt görsel, bir kez üretilir.
class AsphaltDetail extends Component {
  AsphaltDetail(this.arena, {required this.theme}) {
    final hw = arena.x / 2;
    final hh = arena.y / 2;
    final rng = Random(7);
    if (theme.snow) {
      final flakes = (arena.x * arena.y * 0.05).round().clamp(0, 130);
      for (var i = 0; i < flakes; i++) {
        _snow.add(_Flake(
          rng.nextDouble() * arena.x - hw,
          rng.nextDouble() * arena.y - hh,
          rng.nextDouble() * 0.12 + 0.05,
          rng.nextDouble() * 1.6 + 1.1, // düşme hızı m/s
          (rng.nextDouble() - 0.5) * 0.8, // yatay sürüklenme
        ));
      }
    }
    final area = arena.x * arena.y;
    for (var i = 0; i < (area * 0.024).round(); i++) {
      _patches.add((
        Offset(rng.nextDouble() * arena.x - hw, rng.nextDouble() * arena.y - hh),
        rng.nextDouble() * 1.1 + 0.3,
        rng.nextBool()
            ? Color.fromRGBO(0, 0, 0, rng.nextDouble() * 0.04 + 0.015)
            : Color.fromRGBO(255, 255, 255, rng.nextDouble() * 0.015 + 0.008),
      ));
    }
    for (var i = 0; i < 7; i++) {
      final start = Offset(
          rng.nextDouble() * (arena.x - 2) - (hw - 1),
          rng.nextDouble() * (arena.y - 2) - (hh - 1));
      final points = <Offset>[start];
      var p = start;
      final segments = rng.nextInt(4) + 3;
      for (var s = 0; s < segments; s++) {
        p += Offset(rng.nextDouble() * 2.4 - 1.2, rng.nextDouble() * 2.4 - 1.2);
        points.add(p);
      }
      _cracks.add(points);
    }
    for (var i = 0; i < 2; i++) {
      _manholes.add(Offset(
          rng.nextDouble() * (arena.x - 4) - (hw - 2),
          rng.nextDouble() * (arena.y - 4) - (hh - 2)));
    }
  }

  final Vector2 arena;
  final LevelTheme theme;
  final List<(Offset, double, Color)> _patches = [];
  final List<List<Offset>> _cracks = [];
  final List<Offset> _manholes = [];
  final List<_Flake> _snow = [];

  @override
  void render(Canvas canvas) {
    // Gerçek asfalt dokusu (seamless), yoksa düz gri
    final full = Rect.fromLTRB(
        -arena.x / 2 - 1, -arena.y / 2 - 1, arena.x / 2 + 1, arena.y / 2 + 1);
    final ground = Flame.images.containsKey('asphalt.jpg')
        ? Flame.images.fromCache('asphalt.jpg')
        : null;
    if (ground != null) {
      final s = 5.0 / ground.width; // ~5 m karo → doku ince görünür
      canvas.drawRect(
        full,
        Paint()
          ..shader = ImageShader(
            ground,
            TileMode.repeated,
            TileMode.repeated,
            Float64List.fromList(
                [s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
          ),
      );
    } else {
      canvas.drawRect(full, Paint()..color = const Color(0xFF3A3E44));
    }
    for (final (center, radius, color) in _patches) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    }
    final crackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.05
      ..color = const Color(0x33101215);
    for (final points in _cracks) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, crackPaint);
    }

    for (final c in _manholes) {
      canvas.drawCircle(c, 0.55, Paint()..color = const Color(0xFF1C1F23));
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.08
        ..color = const Color(0xFF31363C);
      canvas.drawCircle(c, 0.55, ring);
      canvas.drawCircle(c, 0.32, ring..strokeWidth = 0.05);
      for (var i = 0; i < 4; i++) {
        final a = i * pi / 4 + 0.4;
        canvas.drawLine(
          c + Offset(cos(a), sin(a)) * 0.12,
          c + Offset(cos(a), sin(a)) * 0.28,
          ring,
        );
      }
    }

    final hw = arena.x / 2 + 1;
    final hh = arena.y / 2 + 1;

    // Kata özel atmosfer washi (akşam/gece/kar tonu)
    if (theme.ambient.a > 0) {
      canvas.drawRect(full, Paint()..color = theme.ambient);
    }

    // Vinyet (tema tonunda)
    canvas.drawRect(
      full,
      Paint()
        ..shader = Gradient.radial(
          Offset.zero,
          max(hw, hh) * 1.15,
          [const Color(0x00000000), Color(theme.vignette)],
          const [0.55, 1.0],
        ),
    );

    // Kar taneleri (Kat 5) — düşen, en üstte
    if (_snow.isNotEmpty) {
      final flake = Paint()..color = const Color(0xE6FFFFFF);
      for (final f in _snow) {
        canvas.drawCircle(Offset(f.x, f.y), f.r, flake);
      }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_snow.isEmpty) return;
    final hw = arena.x / 2, hh = arena.y / 2;
    for (final f in _snow) {
      f.y += f.vy * dt;
      f.x += f.vx * dt;
      if (f.y > hh + 0.5) {
        f.y = -hh - 0.5;
        f.x = (f.x + hw) % arena.x - hw;
      }
    }
  }
}

/// Düşen kar tanesi (Kat 5 teması) — konum/hız mutable.
class _Flake {
  _Flake(this.x, this.y, this.r, this.vy, this.vx);
  double x, y, vx, vy;
  final double r;
}

/// Park halindeki araç — statik gövde. Altına park yeri çizgisi çizer.
class ParkedCar extends BodyComponent {
  ParkedCar({
    required Vector2 position,
    required this.color,
    double angle = 0,
    this.carWidth = Car.carWidth,
    this.carLength = Car.carLength,
  })  : _spotPosition = position,
        _spotAngle = angle;

  final Vector2 _spotPosition;
  final double _spotAngle;
  final Color color;
  final double carWidth;
  final double carLength;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(
      position: _spotPosition,
      angle: _spotAngle,
      userData: this,
    ));
    final shape = PolygonShape()..setAsBoxXY(carWidth / 2, carLength / 2);
    b.createFixture(FixtureDef(shape, friction: 0.4, restitution: 0.1));
    return b;
  }

  @override
  void render(Canvas canvas) {
    drawCar(canvas,
        color: color,
        spriteKey: spriteForColor(color),
        width: carWidth,
        length: carLength);
  }
}

/// Trafik dubası — dinamik, düşük kütle (çarpınca devrilir/kayar). Dokunmak
/// hasar sayar; slalomda hiç değmeden geçmek gerekir.
class Cone extends BodyComponent {
  Cone(this._start);

  final Vector2 _start;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(
      type: BodyType.dynamic,
      position: _start.clone(),
      userData: this,
      linearDamping: 4.0,
      angularDamping: 4.0,
    ));
    final shape = CircleShape()..radius = 0.32;
    b.createFixture(FixtureDef(shape, density: 0.4, friction: 0.5, restitution: 0.2));
    return b;
  }

  void resetToStart() {
    body.setTransform(_start.clone(), 0);
    body.linearVelocity = Vector2.zero();
    body.angularVelocity = 0;
  }

  @override
  void render(Canvas canvas) {
    canvas.drawCircle(const Offset(0.05, 0.06), 0.36,
        Paint()..color = const Color(0x44000000));
    final img = Flame.images.containsKey('cone.png')
        ? Flame.images.fromCache('cone.png')
        : null;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: 0.85, height: 0.85),
        Paint()
          ..filterQuality = FilterQuality.high
          ..isAntiAlias = true,
      );
      return;
    }
    canvas.drawCircle(Offset.zero, 0.32, Paint()..color = const Color(0xFFFF6D00));
    canvas.drawCircle(Offset.zero, 0.20, Paint()..color = const Color(0xFFFFF3E0));
    canvas.drawCircle(Offset.zero, 0.10, Paint()..color = const Color(0xFFFF6D00));
  }
}

/// Toplanabilir coin — sensor gövde; araç üstünden geçince toplanır (dönen
/// altın disk animasyonu). Çarpışma [Car.beginContact]'te ele alınır.
class Coin extends BodyComponent {
  Coin(this._pos);

  final Vector2 _pos;
  bool collected = false;
  double _t = 0;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(position: _pos.clone(), userData: this));
    final shape = CircleShape()..radius = 0.55;
    b.createFixture(FixtureDef(shape, isSensor: true));
    return b;
  }

  void collect() => collected = true;
  void resetToStart() {
    collected = false;
    _t = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(Canvas canvas) {
    if (collected) return;
    final bob = sin(_t * 3) * 0.04;
    final spin = cos(_t * 3.2).abs() * 0.78 + 0.22; // yatay daralma (dönme)
    canvas.save();
    canvas.translate(0, bob);
    // Gölge/parıltı
    canvas.drawCircle(const Offset(0.05, 0.08), 0.5,
        Paint()..color = const Color(0x33000000));
    canvas.scale(spin, 1);
    canvas.drawCircle(
        Offset.zero, 0.42, Paint()..color = const Color(0xFFFFD23F));
    canvas.drawCircle(
        Offset.zero, 0.42,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.09
          ..color = const Color(0xFFC8901A));
    canvas.drawCircle(
        Offset.zero, 0.24,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.07
          ..color = const Color(0x66FFFFFF));
    canvas.restore();
  }
}

/// Kinematik hareketli araç: [MovingCarDef.path] boyunca gider, yönüne döner.
class MovingCar extends BodyComponent {
  MovingCar(this.def, {this.carWidth = Car.carWidth, this.carLength = Car.carLength});

  final MovingCarDef def;
  final double carWidth;
  final double carLength;
  late int _targetIdx;
  late int _dir;

  @override
  Body createBody() {
    renderBody = false;
    final start =
        def.startReversed ? def.path.last.clone() : def.path.first.clone();
    final b = world.createBody(BodyDef(
      type: BodyType.kinematic,
      position: start,
      userData: this,
    ));
    final shape = PolygonShape()..setAsBoxXY(carWidth / 2, carLength / 2);
    b.createFixture(FixtureDef(shape, density: 1.0));
    _initPath();
    return b;
  }

  void _initPath() {
    if (def.startReversed) {
      _targetIdx = def.path.length - 2;
      _dir = -1;
    } else {
      _targetIdx = 1 % def.path.length;
      _dir = 1;
    }
  }

  void resetToStart() {
    final start =
        def.startReversed ? def.path.last.clone() : def.path.first.clone();
    body.setTransform(start, body.angle);
    body.linearVelocity = Vector2.zero();
    _initPath();
  }

  void _advance() {
    if (def.loop) {
      _targetIdx = (_targetIdx + 1) % def.path.length;
    } else {
      if (_targetIdx + _dir < 0 || _targetIdx + _dir >= def.path.length) {
        _dir = -_dir;
      }
      _targetIdx += _dir;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (def.path.length < 2) return; // güvenlik: tek noktalı yolda hareket yok
    final target = def.path[_targetIdx];
    final toT = target - body.position;
    if (toT.length <= def.speed * dt || toT.length < 1e-4) {
      _advance();
    }
    final dir = def.path[_targetIdx] - body.position;
    if (dir.length > 1e-4) {
      final v = dir.normalized() * def.speed;
      body.linearVelocity = v;
      body.setTransform(body.position, atan2(v.x, -v.y));
    } else {
      body.linearVelocity = Vector2.zero();
    }
  }

  @override
  void render(Canvas canvas) {
    drawCar(canvas,
        color: def.color,
        brakeLights: true,
        spriteKey: spriteForColor(def.color),
        width: carWidth,
        length: carLength);
  }
}

/// Kinematik bariyer: iki nokta arası kayan pano veya pivot etrafında salınan
/// bomlu kapı.
class MovingBarrier extends BodyComponent {
  MovingBarrier(this.def);

  final BarrierDef def;
  bool _towardTo = true;

  @override
  Body createBody() {
    renderBody = false;
    if (def.rotating) {
      final b = world.createBody(BodyDef(
        type: BodyType.kinematic,
        position: def.pivot.clone(),
        angle: def.minAngle,
        userData: this,
      ));
      final shape = PolygonShape()
        ..setAsBox(def.length / 2, def.thickness / 2, Vector2(def.length / 2, 0), 0);
      b.createFixture(FixtureDef(shape, density: 1.0));
      b.angularVelocity = def.omega;
      return b;
    } else {
      final b = world.createBody(BodyDef(
        type: BodyType.kinematic,
        position: def.from.clone(),
        userData: this,
      ));
      final shape = PolygonShape()..setAsBoxXY(def.size.x / 2, def.size.y / 2);
      b.createFixture(FixtureDef(shape, density: 1.0));
      return b;
    }
  }

  void resetToStart() {
    if (def.rotating) {
      body.setTransform(def.pivot.clone(), def.minAngle);
      body.angularVelocity = def.omega;
    } else {
      body.setTransform(def.from.clone(), 0);
      body.linearVelocity = Vector2.zero();
      _towardTo = true;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (def.rotating) {
      var w = body.angularVelocity;
      if (body.angle >= def.maxAngle && w > 0) w = -def.omega;
      if (body.angle <= def.minAngle && w < 0) w = def.omega;
      body.angularVelocity = w;
    } else {
      final target = _towardTo ? def.to : def.from;
      if ((target - body.position).length <= def.speed * dt) {
        _towardTo = !_towardTo;
      }
      final t2 = _towardTo ? def.to : def.from;
      body.linearVelocity = (t2 - body.position).normalized() * def.speed;
    }
  }

  @override
  void render(Canvas canvas) {
    if (def.rotating) {
      _drawStripedBar(canvas, def.length, def.thickness);
      // Pivot göbeği
      canvas.drawCircle(Offset.zero, def.thickness * 0.7,
          Paint()..color = const Color(0xFF37474F));
      canvas.drawCircle(Offset.zero, def.thickness * 0.4,
          Paint()..color = const Color(0xFFB0BEC5));
    } else {
      _drawStripedBox(canvas, def.size.x, def.size.y);
    }
  }

  void _drawStripedBar(Canvas canvas, double length, double thickness) {
    final rr = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, -thickness / 2, length, thickness),
      Radius.circular(thickness * 0.4),
    );
    canvas.save();
    canvas.clipRRect(rr);
    var x = 0.0;
    var red = true;
    while (x < length) {
      canvas.drawRect(
        Rect.fromLTWH(x, -thickness / 2, thickness, thickness),
        Paint()..color = red ? const Color(0xFFD32F2F) : const Color(0xFFECEFF1),
      );
      x += thickness;
      red = !red;
    }
    canvas.restore();
    canvas.drawRRect(
      rr,
      Paint()
        ..color = const Color(0x66000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.04,
    );
  }

  void _drawStripedBox(Canvas canvas, double w, double h) {
    final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(0.12));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(rect, Paint()..color = const Color(0xFFD32F2F));
    final stripe = Paint()
      ..color = const Color(0xFFECEFF1)
      ..strokeWidth = 0.3;
    final d = w + h;
    for (var s = -d; s <= d; s += 0.6) {
      canvas.drawLine(
          Offset(rect.left + s, rect.bottom), Offset(rect.left + s + d, rect.bottom - d), stripe);
    }
    canvas.restore();
    canvas.drawRRect(
      rr,
      Paint()
        ..color = const Color(0x88000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05,
    );
  }
}

/// Hedef park yeri: kesikli çizgili U şekli. Fizik gövdesi yok —
/// başarı kontrolü [ParkingGame] tarafından geometrik yapılır.
class ParkingSpot extends PositionComponent with HasGameReference<ParkingGame> {
  ParkingSpot({
    required Vector2 center,
    required this.spotWidth,
    required this.spotDepth,
    double angle = 0,
  }) : super(
          position: center,
          angle: angle,
          size: Vector2(spotWidth, spotDepth),
          anchor: Anchor.center,
        );

  final double spotWidth;
  final double spotDepth;

  double _t = 0; // pulse/ok animasyonu için zaman

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  /// Dünya koordinatındaki nokta bu park yerinin içinde mi?
  bool coversPoint(Vector2 worldPoint) {
    final dx = worldPoint.x - position.x;
    final dy = worldPoint.y - position.y;
    final c = cos(-angle);
    final s = sin(-angle);
    final localX = dx * c - dy * s;
    final localY = dx * s + dy * c;
    return localX.abs() <= spotWidth / 2 && localY.abs() <= spotDepth / 2;
  }

  /// Aracın dört köşesi de içeride mi?
  bool coversCarFully(Car car) => car.worldCorners.every(coversPoint);

  /// Araç park yeriyle hizalı mı? (Geri geri park da geçerli — mod π)
  bool isAligned(double carAngle) {
    var d = (carAngle - angle) % pi;
    if (d > pi / 2) d -= pi;
    if (d < -pi / 2) d += pi;
    return d.abs() < 0.13;
  }

  @override
  void render(Canvas canvas) {
    final parked = game.parked.value;
    // Nefes alan çizgi: hedef gözden kaçmasın
    final pulse = parked ? 1.0 : 0.72 + 0.28 * sin(_t * 2 * pi * 0.8);
    final paint = Paint()
      ..color = parked
          ? const Color(0xFF4CAF50)
          : Color.fromRGBO(255, 255, 255, 0.45 + 0.35 * pulse)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.14
      ..strokeCap = StrokeCap.round;

    // U şekli: sol, üst, sağ kenar — giriş ağzı (alt) açık
    _dashedLine(canvas, Offset.zero, Offset(0, spotDepth), paint);
    _dashedLine(canvas, Offset.zero, Offset(spotWidth, 0), paint);
    _dashedLine(
        canvas, Offset(spotWidth, 0), Offset(spotWidth, spotDepth), paint);

    if (parked) {
      // Yeşil dolgu
      canvas.drawRect(
        Rect.fromLTWH(0, 0, spotWidth, spotDepth),
        Paint()..color = const Color(0x224CAF50),
      );
    } else {
      // "P" işareti
      final pPainter = Paint()
        ..color = const Color(0x66FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.16
        ..strokeCap = StrokeCap.round;
      final cx = spotWidth / 2;
      final cy = spotDepth / 2;
      final path = Path()
        ..moveTo(cx - 0.25, cy + 0.5)
        ..lineTo(cx - 0.25, cy - 0.5)
        ..lineTo(cx + 0.10, cy - 0.5)
        ..arcToPoint(Offset(cx + 0.10, cy + 0.05),
            radius: const Radius.circular(0.30))
        ..lineTo(cx - 0.25, cy + 0.05);
      canvas.drawPath(path, pPainter);

      // Giriş ağzında içeri akan ok işaretleri (chevron)
      final cxm = spotWidth / 2;
      for (var i = 0; i < 3; i++) {
        final phase = (_t * 0.9 + i * 0.33) % 1.0;
        final alpha = (sin(phase * pi)).clamp(0.0, 1.0) * 0.55;
        final y = spotDepth + 0.7 + i * 0.75;
        final chevron = Paint()
          ..color = Color.fromRGBO(255, 255, 255, alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.16
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cxm - 0.5, y + 0.4), Offset(cxm, y), chevron);
        canvas.drawLine(Offset(cxm + 0.5, y + 0.4), Offset(cxm, y), chevron);
      }
    }
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 0.45;
    const gap = 0.28;
    final delta = b - a;
    final length = delta.distance;
    final dir = delta / length;
    var covered = 0.0;
    while (covered < length) {
      final end = min(covered + dash, length);
      canvas.drawLine(a + dir * covered, a + dir * end, paint);
      covered = end + gap;
    }
  }
}
