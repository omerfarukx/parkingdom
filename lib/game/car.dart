import 'dart:math';
import 'dart:ui';

import 'package:flame/flame.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import 'car_types.dart';
import 'city.dart';
import 'parking_game.dart';
import 'track.dart';

/// Park/trafik araçları için çeşitli gerçekçi sprite'lar (renge göre seçilir).
const List<String> carSpriteKeys = [
  'car_sedan.png',
  'ai_taxi.png',
  'ai_police.png',
  'car_hatch.png',
  'car_suv.png',
  'car_sport.png',
  'ai_minitruck.png',
];

String spriteForColor(Color c) =>
    carSpriteKeys[c.hashCode.abs() % carSpriteKeys.length];

/// Oyuncunun sürdüğü araç.
///
/// Fizik modeli: tek rigid body + 4 sanal lastik. Her lastik kendi dünya
/// konumunda yanal hızını söndüren impuls uygular (tutunma), ön lastikler
/// Ackermann geometrisiyle döner. Bu, üstten görünümlü oyunlarda gerçekçi
/// "araba gibi dönme" hissinin standart yoludur (iforce2d tekniğinin
/// eklemsiz varyantı).
///
/// Boyutlar [type]'a (araç sınıfı) bağlıdır; her 30 bölümde sınıf değişir.
class Car extends BodyComponent<ParkingGame> with ContactCallbacks {
  Car({required this.startPosition, this.startAngle = 0, required this.type}) {
    _tireOffsets = [
      Vector2(-tw / 2, -wb / 2),
      Vector2(tw / 2, -wb / 2),
      Vector2(-tw / 2, wb / 2),
      Vector2(tw / 2, wb / 2),
    ];
  }

  final Vector2 startPosition;
  final double startAngle;
  final CarType type;

  // Park halindeki (AI) araçlar için varsayılan sedan boyutları
  static const double carWidth = 1.8;
  static const double carLength = 4.0;

  // Bu aracın gerçek boyutları (sınıfa göre)
  double get w => type.width;
  double get l => type.length;
  double get wb => type.wheelbase; // ön-arka aks arası
  double get tw => type.trackWidth; // sol-sağ lastik arası

  /// -1..1 — HUD/klavyeden gelen hedef direksiyon girişi
  double steerInput = 0;

  /// -1..1 — gaz (+) / fren-geri (-)
  double throttleInput = 0;

  /// 0..1 — fren pedalı: yöne bakmadan aracı durdurur
  double brakeInput = 0;

  /// Vites boşta (N): motor freni yok, araç serbest yuvarlanır
  bool neutral = false;

  double _steerAngle = 0; // mevcut (yumuşatılmış) direksiyon açısı
  bool _showBrakeLights = false;
  bool _showReverseLights = false;
  final List<Vector2?> _prevTirePos = List.filled(4, null);

  /// 0..1 — bu karede lastiklerin ne kadar kaydığı (ses/efekt için)
  double skidIntensity = 0;

  // Partikül emisyonu
  final List<Vector2> _skiddingTirePos = [];
  double _smokeAcc = 0;
  double _exhaustAcc = 0;
  int _smokeTireIdx = 0;

  // Lastik yerel konumları: ön sol, ön sağ, arka sol, arka sağ
  late final List<Vector2> _tireOffsets;

  /// Aracın dünya koordinatındaki dört köşesi (park kontrolü için).
  List<Vector2> get worldCorners => [
        body.worldPoint(Vector2(-w / 2, -l / 2)),
        body.worldPoint(Vector2(w / 2, -l / 2)),
        body.worldPoint(Vector2(w / 2, l / 2)),
        body.worldPoint(Vector2(-w / 2, l / 2)),
      ];

  /// Aracın ileri yöndeki hızı (geri giderken negatif).
  double get forwardSpeed {
    final a = body.angle;
    return Vector2(sin(a), -cos(a)).dot(body.linearVelocity);
  }

  @override
  Body createBody() {
    renderBody = false;
    final def = BodyDef(
      type: BodyType.dynamic,
      position: startPosition,
      angle: startAngle,
      linearDamping: 0.3,
      angularDamping: 1.5,
      bullet: true, // sürekli çarpışma → ince duvarları tünellemez
      userData: this,
    );
    final b = world.createBody(def);
    final shape = PolygonShape()..setAsBoxXY(w / 2, l / 2);
    b.createFixture(
      FixtureDef(shape, density: 1.0, friction: 0.4, restitution: 0.15),
    );
    return b;
  }

  void reset() {
    body.setTransform(startPosition, startAngle);
    body.linearVelocity = Vector2.zero();
    body.angularVelocity = 0;
    _steerAngle = 0;
    steerInput = 0;
    throttleInput = 0;
    brakeInput = 0;
    neutral = false;
    skidIntensity = 0;
    _skiddingTirePos.clear();
    _smokeAcc = 0;
    _exhaustAcc = 0;
    for (var i = 0; i < 4; i++) {
      _prevTirePos[i] = null;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _updateSteering(dt);
    _updateTires(dt);
    final fwd = forwardSpeed;
    _showReverseLights = fwd < -0.3;
    _showBrakeLights = brakeInput > 0.05 ||
        (throttleInput < -0.05 && fwd > 0.2) ||
        (throttleInput > 0.05 && fwd < -0.2);
    _emitParticles(dt, fwd);
  }

  void _emitParticles(double dt, double fwd) {
    // Lastik dumanı — kayma yoğunluğuyla orantılı hızda
    if (skidIntensity > 0.05 && _skiddingTirePos.isNotEmpty) {
      _smokeAcc += skidIntensity * 28 * dt;
      while (_smokeAcc >= 1) {
        _smokeAcc -= 1;
        game.particles.emitSmoke(
            _skiddingTirePos[_smokeTireIdx++ % _skiddingTirePos.length]);
      }
    } else {
      _smokeAcc = 0;
    }

    // Egzoz dumanı — sert kalkışta arkadan püskürür
    if (throttleInput.abs() > 0.6 && fwd.abs() < 3.5) {
      _exhaustAcc += dt * 9;
      while (_exhaustAcc >= 1) {
        _exhaustAcc -= 1;
        final rear = body.worldPoint(Vector2(0, l / 2 + 0.2));
        final a = body.angle;
        game.particles.emitExhaust(rear, Vector2(-sin(a), cos(a)));
      }
    } else {
      _exhaustAcc = 0;
    }
  }

  void _updateSteering(double dt) {
    final t = game.tuning;
    // Hıza duyarlı direksiyon: yavaşken tam kilit, hızlandıkça kısılır —
    // yüksek hızda savrulmayı önler, park manevrasında çeviklik verir.
    final speedFactor =
        1 / (1 + forwardSpeed.abs() * t.steerSpeedSensitivity * 10);
    final target = steerInput.clamp(-1.0, 1.0) * t.maxSteerAngle * speedFactor;
    // Merkeze dönüş, kilide gitmekten daha hızlı (gerçek direksiyon hissi)
    final returning = steerInput.abs() < 0.05 ||
        (target - _steerAngle).sign != target.sign && _steerAngle != 0;
    final rate = returning ? t.steerReturnSpeed : t.steerSpeed;
    final maxDelta = rate * dt;
    _steerAngle += (target - _steerAngle).clamp(-maxDelta, maxDelta);
  }

  /// Ackermann geometrisi: virajın içindeki lastik dıştakinden daha
  /// keskin döner — gerçek arabalardaki gibi.
  double _tireSteerAngle(bool isLeftTire) {
    final s = _steerAngle;
    if (s.abs() < 0.001) return s;
    final radius = wb / tan(s.abs());
    final inner = atan(wb / max(radius - tw / 2, 0.5));
    final outer = atan(wb / (radius + tw / 2));
    final turningRight = s > 0;
    final isInner = turningRight ? !isLeftTire : isLeftTire;
    final a = isInner ? inner : outer;
    return turningRight ? a : -a;
  }

  void _updateTires(double dt) {
    final t = game.tuning;
    final tireMass = body.mass / 4;
    // Kare hızından bağımsız tutunma için impuls sınırını dt ile ölçekle
    final maxLateralImpulse = t.tireGrip * tireMass * dt * 60;
    var skidTotal = 0.0;
    _skiddingTirePos.clear();

    for (var i = 0; i < 4; i++) {
      final isFront = i < 2;
      final isLeft = i.isEven;
      final worldPos = body.worldPoint(_tireOffsets[i]);
      final steer = isFront ? _tireSteerAngle(isLeft) : 0.0;
      final tireAngle = body.angle + steer;
      final forwardDir = Vector2(sin(tireAngle), -cos(tireAngle));
      final rightDir = Vector2(cos(tireAngle), sin(tireAngle));
      final vel = body.linearVelocityFromWorldPoint(worldPos);

      // Yanal kayma söndürme — tutunma. Sınırı aşarsa araç kayar (drift).
      final lateralSpeed = rightDir.dot(vel);
      final neededImpulse = -lateralSpeed * tireMass;
      final impulse =
          neededImpulse.clamp(-maxLateralImpulse, maxLateralImpulse);
      body.applyLinearImpulse(rightDir * impulse, point: worldPos);

      // Lastik kayıyorsa iz bırak
      final skidding = neededImpulse.abs() > maxLateralImpulse * 1.05;
      final prev = _prevTirePos[i];
      if (skidding && prev != null) {
        game.skidMarks.addSegment(prev, worldPos);
      }
      if (skidding) {
        skidTotal +=
            (neededImpulse.abs() / maxLateralImpulse - 1).clamp(0.0, 1.0);
        _skiddingTirePos.add(worldPos.clone());
      }
      _prevTirePos[i] = worldPos.clone();

      // Çekiş/fren — önden çekişli: kuvvet dönen ön lastik yönünde uygulanır
      if (isFront) {
        final tireForwardSpeed = forwardDir.dot(vel);
        double force = 0;
        if (brakeInput > 0.01) {
          // Fren pedalı: harekete ters, hız sıfıra yaklaştıkça yumuşayan
          // kuvvet — durunca titreşim/geri sekme yapmaz
          force = (-tireForwardSpeed * 60)
                  .clamp(-t.brakeForce / 2, t.brakeForce / 2) *
              brakeInput;
        } else if (throttleInput > 0.01) {
          if (tireForwardSpeed < -0.3) {
            // Geri giderken ileri basılıyor → önce fren
            force = t.brakeForce / 2;
          } else if (tireForwardSpeed < t.maxForwardSpeed * throttleInput) {
            force = t.driveForce / 2;
          }
        } else if (throttleInput < -0.01) {
          if (tireForwardSpeed > 0.3) {
            // İleri giderken geri basılıyor → önce fren, durunca geri vites
            force = -t.brakeForce / 2;
          } else if (tireForwardSpeed >
              -t.maxReverseSpeed * throttleInput.abs()) {
            force = -t.driveForce / 2;
          }
        } else if (neutral) {
          // Boşta (N): motor freni yok — serbest yuvarlanma
          force = 0;
        } else {
          // Gaz yok: motor freni — araç kısa mesafede kendiliğinden durur
          force = (-tireForwardSpeed * t.engineBrakeCoef)
              .clamp(-t.brakeForce / 2, t.brakeForce / 2);
        }
        if (force != 0) {
          body.applyForce(forwardDir * force, point: worldPos);
        }
      }
    }
    skidTotal /= 2; // iki lastik tam kayarsa 1.0'a ulaşır
    // Gıcırtı ancak araç hareket ederken anlamlı
    skidIntensity =
        (skidTotal * (body.linearVelocity.length / 2.5)).clamp(0.0, 1.0);
  }

  @override
  void beginContact(Object other, Contact contact) {
    // Coin topla (sensor)
    if (other is Coin) {
      game.collectCoin(other);
      return;
    }
    // Yayaya çarpmak ölümcül — ayrı ele alınır
    if (other is Pedestrian) {
      game.onPedestrianHit();
      return;
    }
    // Her temas hasar sayar — dubalar dahil (zor mod)
    final impactSpeed = body.linearVelocity.length;
    final wm = WorldManifold();
    contact.getWorldManifold(wm);
    final at = contact.manifold.pointCount > 0
        ? wm.points[0].clone()
        : body.position.clone();
    game.onCarHit(impactSpeed, at);
  }

  @override
  void render(Canvas canvas) {
    // Gece farları — aracın önünden ileri (-y) ışık konileri
    if (game.level.theme.headlights) {
      final front = -l / 2;
      for (final sx in [-w * 0.28, w * 0.28]) {
        final path = Path()
          ..moveTo(sx - 0.25, front)
          ..lineTo(sx - 1.7, front - 6.5)
          ..lineTo(sx + 1.7, front - 6.5)
          ..lineTo(sx + 0.25, front)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..shader = Gradient.linear(
              Offset(sx, front),
              Offset(sx, front - 6.5),
              const [Color(0x88FFF4C4), Color(0x00FFF4C4)],
            ),
        );
      }
    }
    drawCar(
      canvas,
      color: type.color,
      frontSteerLeft: _tireSteerAngle(true),
      frontSteerRight: _tireSteerAngle(false),
      brakeLights: _showBrakeLights,
      reverseLights: _showReverseLights,
      width: w,
      length: l,
      style: type.style,
      spriteKey: type.sprite,
      tint: playerColor, // oyuncu aracı belirgin farklı renge boyanır
    );
  }
}

/// Oyuncu aracının imza rengi — tüm AI/park araçlarından ayrışır.
const Color playerColor = Color(0xFF2F7BFF);

/// Üstten görünüm araç çizimi. Canvas, aracın merkezinde ve aracın
/// rotasyonunda; birimler metre. Çizim tabanı 1.8×4.0 sedan; [width]/[length]
/// verilince tüm detay orantılı ölçeklenir. Hem oyuncu hem park/trafik
/// araçları bunu kullanır.
void drawCar(
  Canvas canvas, {
  required Color color,
  double frontSteerLeft = 0,
  double frontSteerRight = 0,
  bool brakeLights = false,
  bool reverseLights = false,
  double width = Car.carWidth,
  double length = Car.carLength,
  CarStyle style = CarStyle.sedan,
  String? spriteKey,
  Color? tint,
}) {
  // Gerçek sprite varsa onu çiz (Kenney), yoksa vektör yedek çizim
  final img = (spriteKey != null && Flame.images.containsKey(spriteKey))
      ? Flame.images.fromCache(spriteKey)
      : null;
  if (img != null) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: const Offset(0.09, 0.13), width: width, height: length),
        const Radius.circular(0.5),
      ),
      Paint()..color = const Color(0x55000000),
    );
    final dst = Rect.fromCenter(center: Offset.zero, width: width, height: length);
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
    // Boya: sprite'ın üstüne imza rengini araç şekliyle sınırlı yıka (srcATop).
    if (tint != null) {
      canvas.drawImageRect(
        img,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.high
          ..isAntiAlias = true
          ..colorFilter = ColorFilter.mode(tint, BlendMode.srcATop)
          ..color = const Color(0xC4FFFFFF), // ~0.77 boya yoğunluğu
      );
    }
    if (brakeLights) {
      final g = Paint()..color = const Color(0x66FF1744);
      canvas.drawCircle(Offset(-width * 0.26, length * 0.44), 0.28, g);
      canvas.drawCircle(Offset(width * 0.26, length * 0.44), 0.28, g);
    }
    return;
  }

  canvas.save();
  canvas.scale(width / Car.carWidth, length / Car.carLength);
  const w = Car.carWidth;
  const l = Car.carLength;

  // Gölge
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0.07, 0.10), width: w, height: l),
      const Radius.circular(0.5),
    ),
    Paint()..color = const Color(0x55000000),
  );

  // Lastikler
  final tirePaint = Paint()..color = const Color(0xFF17181A);
  final tireRect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: 0.34, height: 0.74),
    const Radius.circular(0.10),
  );
  const baseWb = 2.6; // çizim tabanı sedan aks aralığı
  final tireSpots = [
    (const Offset(-0.80, -baseWb / 2), frontSteerLeft),
    (const Offset(0.80, -baseWb / 2), frontSteerRight),
    (const Offset(-0.80, baseWb / 2), 0.0),
    (const Offset(0.80, baseWb / 2), 0.0),
  ];
  for (final (offset, steer) in tireSpots) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    if (steer != 0) canvas.rotate(steer);
    canvas.drawRRect(tireRect, tirePaint);
    canvas.restore();
  }

  // Gövde
  final bodyRRect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w, height: l),
    const Radius.circular(0.48),
  );
  canvas.drawRRect(bodyRRect, Paint()..color = color);
  // Boya ışıltısı: burun aydınlık, kuyruğa doğru gölgelenir — hacim hissi
  canvas.drawRRect(
    bodyRRect,
    Paint()
      ..shader = Gradient.linear(
        Offset(0, -l / 2),
        Offset(0, l / 2),
        const [Color(0x30FFFFFF), Color(0x00FFFFFF), Color(0x22000000)],
        const [0.0, 0.45, 1.0],
      ),
  );
  canvas.drawRRect(
    bodyRRect,
    Paint()
      ..color = const Color(0x33000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.07,
  );

  // Yan aynalar
  final mirrorPaint = Paint()
    ..color = Color.lerp(color, const Color(0xFF000000), 0.25)!;
  for (final dx in [-(w / 2 + 0.10), w / 2 + 0.10]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(dx, -0.72), width: 0.22, height: 0.32),
        const Radius.circular(0.08),
      ),
      mirrorPaint,
    );
  }

  // Camlar (ön cam + arka cam + tavan)
  final glassPaint = Paint()..color = const Color(0xE01B2430);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 0.05), width: 1.46, height: 1.9),
      const Radius.circular(0.35),
    ),
    glassPaint,
  );
  // Tavan — gövde renginin koyusu
  final roofColor = Color.lerp(color, const Color(0xFF000000), 0.18)!;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 0.12), width: 1.34, height: 1.1),
      const Radius.circular(0.28),
    ),
    Paint()..color = roofColor,
  );

  // Sınıfa özgü ayırt edici detaylar
  _drawStyleDetail(canvas, style, color);

  // Farlar (ön)
  final headlightPaint = Paint()..color = const Color(0xFFFFF3C4);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(-0.55, -1.92), width: 0.42, height: 0.14),
      const Radius.circular(0.06),
    ),
    headlightPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0.55, -1.92), width: 0.42, height: 0.14),
      const Radius.circular(0.06),
    ),
    headlightPaint,
  );

  // Stop lambaları (arka) — fren yapınca parlar
  final tailColor = brakeLights ? const Color(0xFFFF1744) : const Color(0xFF8C1D18);
  final tailPaint = Paint()..color = tailColor;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(-0.55, 1.92), width: 0.42, height: 0.14),
      const Radius.circular(0.06),
    ),
    tailPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0.55, 1.92), width: 0.42, height: 0.14),
      const Radius.circular(0.06),
    ),
    tailPaint,
  );
  if (brakeLights) {
    // Fren parlaması
    canvas.drawCircle(const Offset(-0.55, 1.95), 0.28,
        Paint()..color = const Color(0x44FF1744));
    canvas.drawCircle(const Offset(0.55, 1.95), 0.28,
        Paint()..color = const Color(0x44FF1744));
  }
  if (reverseLights) {
    final revPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(-0.20, 1.94), width: 0.18, height: 0.10),
        const Radius.circular(0.04),
      ),
      revPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0.20, 1.94), width: 0.18, height: 0.10),
        const Radius.circular(0.04),
      ),
      revPaint,
    );
  }

  canvas.restore();
}

/// Araç sınıfına göre küçük ayırt edici çizim (taban 1.8×4.0 koordinatı).
void _drawStyleDetail(Canvas canvas, CarStyle style, Color color) {
  switch (style) {
    case CarStyle.sport:
      // Kaputtan bagaja iki yarış şeridi
      final stripe = Paint()..color = const Color(0x33FFFFFF);
      for (final dx in [-0.22, 0.22]) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(dx, 0), width: 0.16, height: 3.4),
          stripe,
        );
      }
    case CarStyle.suv:
      // Tavan portbagaj çubukları
      final rack = Paint()
        ..color = const Color(0x552B2B2B)
        ..strokeWidth = 0.06;
      for (final dx in [-0.4, 0.0, 0.4]) {
        canvas.drawLine(Offset(dx, -0.35), Offset(dx, 0.6), rack);
      }
    case CarStyle.truck:
      // Arka kasa (yük bölmesi)
      final bed = Color.lerp(color, const Color(0xFF000000), 0.35)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 1.1), width: 1.5, height: 1.7),
          const Radius.circular(0.12),
        ),
        Paint()..color = bed,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 1.1), width: 1.5, height: 1.7),
          const Radius.circular(0.12),
        ),
        Paint()
          ..color = const Color(0x44000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.05,
      );
    case CarStyle.hatchback:
    case CarStyle.sedan:
      break;
  }
}
