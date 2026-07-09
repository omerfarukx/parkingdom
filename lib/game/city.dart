import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import 'car.dart';

// ===========================================================================
//  ŞEHİR ORTAMI — cadde/kavşak: yol, kaldırım, bina, trafik ışığı, ışığa uyan
//  akan trafik ve yaya geçidinden geçen yayalar. Otopark ortamından tamamen
//  farklı bir dünya (FAZ 3 — büyük şehir, stage 1).
// ===========================================================================

/// Trafik ışığı faz döngüsü. Tek örnek tüm şehir bileşenlerince paylaşılır:
/// araçlara yeşil (yaya bekler) → sarı → kırmızı (yaya yürür).
class CitySignal {
  CitySignal({this.green = 6.0, this.yellow = 1.6, this.red = 5.0});
  final double green, yellow, red;
  double _t = 0;

  double get _period => green + yellow + red;
  void update(double dt) => _t = (_t + dt) % _period;
  void reset() => _t = 0;

  /// Araçlar geçebilir mi? (yeşil)
  bool get carsMayGo => _t < green;

  /// Sarı mı? (araçlar durmaya hazırlanır)
  bool get isYellow => _t >= green && _t < green + yellow;

  /// Yayalar yürüyebilir mi? (araç kırmızı)
  bool get pedsMayWalk => _t >= green + yellow;

  /// 0 kırmızı · 1 sarı · 2 yeşil
  int get lamp => carsMayGo ? 2 : (isYellow ? 1 : 0);
}

/// Yolun sürülebilir dikdörtgeni + kaldırım/orta çizgi/yaya geçidi çizimi.
class CityDef {
  CityDef({
    required this.roadCenter,
    required this.roadSize,
    required this.crosswalkX,
    required this.lightPos,
    required this.cars,
    required this.peds,
    required this.buildings,
    this.hasSignal = true,
    this.hasCrosswalk = true,
  });
  final Vector2 roadCenter;
  final Vector2 roadSize; // sürülebilir yol (kaldırımlar arası)
  final double crosswalkX;
  final Vector2 lightPos;
  final List<CityCarDef> cars;
  final List<PedestrianDef> peds;
  final List<BuildingDef> buildings;
  final bool hasSignal; // trafik ışığı var mı (sakin sokakta yok)
  final bool hasCrosswalk; // yaya geçidi zebra çizilsin mi
}

/// Yatay yolda (x ekseni) giden trafik aracı; kırmızıda [stopX] öncesinde durur.
class CityCarDef {
  CityCarDef({
    required this.from,
    required this.to,
    required this.stopX,
    this.speed = 3.0,
    required this.color,
    this.size,
  });
  final Vector2 from, to;
  final double stopX;
  final double speed;
  final Color color;
  final Vector2? size; // araç boyutu (o katın aracıyla aynı)
}

/// Yaya geçidinden ([a]→[b]) karşıdan karşıya geçen yaya; yaya yeşilinde yürür.
class PedestrianDef {
  PedestrianDef({required this.a, required this.b, this.speed = 1.2});
  final Vector2 a, b;
  final double speed;
}

class BuildingDef {
  BuildingDef({required this.center, required this.size, required this.color});
  final Vector2 center, size;
  final Color color;
}

/// Yol zemini: asfalt üstüne kaldırımlar, orta şerit çizgisi, yaya geçidi ve
/// durma çizgisi çizer. Salt görsel.
class RoadDetail extends Component {
  RoadDetail(this.def);
  final CityDef def;

  @override
  void render(Canvas canvas) {
    final rc = def.roadCenter;
    final rs = def.roadSize;
    final roadTop = rc.y - rs.y / 2;
    final roadBot = rc.y + rs.y / 2;
    final left = rc.x - rs.x / 2;
    final right = rc.x + rs.x / 2;

    // Kaldırımlar (yolun üstü/altı) — açık gri bantlar
    final walk = Paint()..color = const Color(0xFF6B7178);
    final curb = Paint()..color = const Color(0xFF8A9199);
    canvas.drawRect(
        Rect.fromLTRB(left, roadTop - 4.0, right, roadTop), walk);
    canvas.drawRect(
        Rect.fromLTRB(left, roadBot, right, roadBot + 4.0), walk);
    // Bordür şeridi
    canvas.drawRect(Rect.fromLTRB(left, roadTop - 0.18, right, roadTop), curb);
    canvas.drawRect(Rect.fromLTRB(left, roadBot, right, roadBot + 0.18), curb);

    // Orta şerit — kesikli sarı
    final lane = Paint()
      ..color = const Color(0xFFF3C43A)
      ..strokeWidth = 0.14
      ..strokeCap = StrokeCap.round;
    for (var x = left + 1.0; x < right; x += 2.2) {
      canvas.drawLine(Offset(x, rc.y), Offset(x + 1.2, rc.y), lane);
    }

    if (def.hasCrosswalk) {
      // Durma çizgisi (yaya geçidinin araç tarafında)
      final stop = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 0.22;
      canvas.drawLine(Offset(def.crosswalkX - 1.7, roadTop),
          Offset(def.crosswalkX - 1.7, roadBot), stop);

      // Yaya geçidi — beyaz zebra şeritleri
      final zebra = Paint()..color = const Color(0xE6FFFFFF);
      for (var y = roadTop + 0.3; y < roadBot - 0.2; y += 0.9) {
        canvas.drawRect(Rect.fromLTWH(def.crosswalkX - 0.7, y, 1.4, 0.5), zebra);
      }
    }
  }
}

/// Bina — statik engel, pencereli cephe. Cadde arka planı.
class Building extends BodyComponent {
  Building(this.def);
  final BuildingDef def;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(position: def.center, userData: this));
    b.createFixture(FixtureDef(
        PolygonShape()..setAsBoxXY(def.size.x / 2, def.size.y / 2),
        friction: 0.6));
    return b;
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromCenter(
        center: Offset.zero, width: def.size.x, height: def.size.y);
    canvas.drawRect(rect, Paint()..color = def.color);
    // Gölge kenar
    canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0x33000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.12);
    // Pencere ızgarası
    final win = Paint()..color = const Color(0x552B3440);
    for (var x = -def.size.x / 2 + 0.7; x < def.size.x / 2 - 0.4; x += 1.1) {
      for (var y = -def.size.y / 2 + 0.6; y < def.size.y / 2 - 0.4; y += 1.0) {
        canvas.drawRect(Rect.fromLTWH(x, y, 0.55, 0.6), win);
      }
    }
  }
}

/// Trafik ışığı direği + 3 lamba. Paylaşılan [signal]'i günceller (tek sahip).
class TrafficLight extends Component {
  TrafficLight(this.signal, this.pos);
  final CitySignal signal;
  final Vector2 pos;

  @override
  void update(double dt) {
    super.update(dt);
    signal.update(dt);
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(pos.x, pos.y);
    // Direk
    canvas.drawRect(Rect.fromLTWH(-0.09, 0, 0.18, 2.4),
        Paint()..color = const Color(0xFF2A2E33));
    // Kutu
    final box = Rect.fromCenter(center: const Offset(0, -0.7), width: 0.7, height: 1.8);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(0.12)),
        Paint()..color = const Color(0xFF15181C));
    final lamp = signal.lamp;
    const on = [
      Color(0xFFE53935), // kırmızı
      Color(0xFFFFC107), // sarı
      Color(0xFF43A047), // yeşil
    ];
    for (var i = 0; i < 3; i++) {
      final active = (2 - i) == lamp;
      final c = active ? on[i] : Color.lerp(on[i], const Color(0xFF15181C), 0.72)!;
      canvas.drawCircle(Offset(0, -1.25 + i * 0.55), 0.22, Paint()..color = c);
      if (active) {
        canvas.drawCircle(Offset(0, -1.25 + i * 0.55), 0.34,
            Paint()..color = c.withValues(alpha: 0.28));
      }
    }
    canvas.restore();
  }
}

/// Kinematik trafik aracı: yatay yolda gider, kırmızıda durma çizgisinde durur,
/// karşı uca varınca başa ışınlanır (sürekli akış).
class CityCar extends BodyComponent {
  CityCar(this.def, this.signal);
  final CityCarDef def;
  final CitySignal signal;
  late double _dir; // +1 sağa, -1 sola
  late double _heading;

  @override
  Body createBody() {
    renderBody = false;
    _dir = (def.to.x - def.from.x).sign == 0 ? 1.0 : (def.to.x - def.from.x).sign;
    _heading = _dir > 0 ? pi / 2 : -pi / 2;
    final b = world.createBody(BodyDef(
      type: BodyType.kinematic,
      position: def.from.clone(),
      angle: _heading,
      userData: this,
    ));
    final sw = def.size?.x ?? Car.carWidth;
    final sl = def.size?.y ?? Car.carLength;
    b.createFixture(FixtureDef(
        PolygonShape()..setAsBoxXY(sw / 2, sl / 2),
        density: 1.0));
    return b;
  }

  void resetToStart() {
    body.setTransform(def.from.clone(), _heading);
    body.linearVelocity = Vector2.zero();
  }

  @override
  void update(double dt) {
    super.update(dt);
    final pos = body.position;
    // Karşı uca vardıysa başa dön (akış devam etsin)
    if ((_dir > 0 && pos.x >= def.to.x) || (_dir < 0 && pos.x <= def.to.x)) {
      body.setTransform(Vector2(def.from.x, def.from.y), _heading);
      body.linearVelocity = Vector2.zero();
      return;
    }
    final v = _dir * def.speed;
    final approaching = _dir > 0 ? pos.x < def.stopX : pos.x > def.stopX;
    if (!signal.carsMayGo && approaching) {
      final nextX = pos.x + v * dt;
      final wouldCross = _dir > 0 ? nextX >= def.stopX : nextX <= def.stopX;
      if (wouldCross) {
        body.setTransform(Vector2(def.stopX, def.from.y), _heading);
        body.linearVelocity = Vector2.zero();
        return;
      }
    }
    body.linearVelocity = Vector2(v, 0);
    // Şeritte kal (y sabit)
    body.setTransform(Vector2(pos.x, def.from.y), _heading);
  }

  @override
  void render(Canvas canvas) {
    drawCar(canvas,
        color: def.color,
        brakeLights: true,
        spriteKey: spriteForColor(def.color),
        width: def.size?.x ?? Car.carWidth,
        length: def.size?.y ?? Car.carLength);
  }
}

/// Kinematik yaya: yaya geçidinde [a]↔[b] arası yürür. Uçta (kaldırımda) yaya
/// yeşili beklenir; geçişe başlayınca tamamlar. Araç çarparsa oyun biter.
class Pedestrian extends BodyComponent {
  Pedestrian(this.def, this.signal);
  final PedestrianDef def;
  final CitySignal signal;
  bool _towardB = true;

  @override
  Body createBody() {
    renderBody = false;
    final b = world.createBody(BodyDef(
      type: BodyType.kinematic,
      position: def.a.clone(),
      userData: this,
    ));
    b.createFixture(FixtureDef(CircleShape()..radius = 0.32, density: 0.2));
    return b;
  }

  void resetToStart() {
    body.setTransform(def.a.clone(), 0);
    body.linearVelocity = Vector2.zero();
    _towardB = true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final pos = body.position;
    final target = _towardB ? def.b : def.a;
    final toT = target - pos;
    final atEndpoint = toT.length < 0.2;
    if (atEndpoint) {
      // Kaldırıma vardı — yön çevir, yaya yeşili bekle
      _towardB = !_towardB;
      body.linearVelocity = Vector2.zero();
      return;
    }
    final nearStart = (pos - (_towardB ? def.a : def.b)).length < 0.25;
    if (nearStart && !signal.pedsMayWalk) {
      // Kaldırımda bekliyor; henüz yaya yeşili değil
      body.linearVelocity = Vector2.zero();
      return;
    }
    body.linearVelocity = toT.normalized() * def.speed;
  }

  @override
  void render(Canvas canvas) {
    // Basit yaya: gölge + gövde + baş
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0.04, 0.06), width: 0.5, height: 0.32),
        Paint()..color = const Color(0x44000000));
    canvas.drawCircle(
        Offset.zero, 0.26, Paint()..color = const Color(0xFF3949AB));
    canvas.drawCircle(const Offset(0, -0.02), 0.14,
        Paint()..color = const Color(0xFFF3C9A8));
  }
}
