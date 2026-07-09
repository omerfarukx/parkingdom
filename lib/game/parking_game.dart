import 'dart:math';

import 'package:flame/events.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'car.dart';
import 'car_types.dart';
import 'city.dart';
import 'game_audio.dart';
import 'level.dart';
import 'particles.dart';
import 'skid_marks.dart';
import 'track.dart';
import 'tuning.dart';

/// Vites konumu: Park (el freni), Reverse (geri), Neutral (boş), Drive (ileri).
enum Gear { park, reverse, neutral, drive }

/// Ana oyun sınıfı: level kurulumu, giriş yönetimi, kamera takibi,
/// park başarı kontrolü, yıldız puanlama ve HUD durumu.
class ParkingGame extends Forge2DGame with KeyboardEvents {
  ParkingGame({required this.levelIndex})
      : super(gravity: Vector2.zero(), zoom: 24);

  final int levelIndex;
  LevelDef get level => levelAt(levelIndex);
  CarType get carType => carTypeFor(levelIndex);
  bool get hasNext => levelIndex < levelCount - 1;

  /// Sürüş hissi parametreleri — HUD'daki ayar paneli canlı değiştirir.
  final CarTuning tuning = CarTuning();

  final GameAudio audio = GameAudio();

  /// Titreşim açık mı (ayarlardan; GamePage set eder).
  bool hapticsEnabled = true;
  void _haptic(void Function() f) {
    if (hapticsEnabled) f();
  }

  late final Car car;
  late ParkingSpot spot;
  late final SkidMarks skidMarks;
  late final ParticleField particles;

  // Reset için dinamik engel referansları
  List<Cone> _cones = [];
  List<MovingCar> _movingCars = [];
  List<MovingBarrier> _barriers = [];
  List<CityCar> _cityCars = [];
  List<Pedestrian> _pedestrians = [];
  List<Coin> _coins = [];
  CitySignal? _signal;

  // HUD callback'leri (GamePage tarafından bağlanır)
  VoidCallback? onRequestNext;
  VoidCallback? onRequestMenu;
  void Function(int stars, int coins, double timeSec)? onComplete;

  // HUD'un dinlediği durumlar
  final ValueNotifier<double> speedKmh = ValueNotifier(0);
  final ValueNotifier<int> damage = ValueNotifier(0);
  final ValueNotifier<String> status = ValueNotifier('');
  final ValueNotifier<bool> parked = ValueNotifier(false);
  final ValueNotifier<double> damageFlash = ValueNotifier(0);
  final ValueNotifier<int> earnedStars = ValueNotifier(0);
  final ValueNotifier<double> elapsed = ValueNotifier(0);

  /// Bu bölümde toplanan coin (başarıda hesaba geçer).
  final ValueNotifier<int> coinsCollected = ValueNotifier(0);

  /// Can 1.0→0. Sıfırlanınca [failed] → başarısız. Tek can (devam yok).
  final ValueNotifier<double> health = ValueNotifier(1);
  final ValueNotifier<bool> failed = ValueNotifier(false);

  // Dokunmatik girişler (HUD kontrollerinden)
  double touchSteer = 0; // direksiyon simidi, -1..1
  bool touchGas = false;
  bool touchBrake = false;

  /// Vites: P (park/el freni) · R (geri) · N (boş) · D (ileri)
  final ValueNotifier<Gear> gear = ValueNotifier(Gear.drive);

  // Analog pedal seviyeleri (0..1) — pedala basınca rampayla dolar
  double _gasLevel = 0;
  double _brakeLevel = 0;

  final Set<LogicalKeyboardKey> _pressedKeys = {};
  final Random _rng = Random();
  double _shake = 0;
  double _parkTimer = 0;
  double _hitCooldown = 0;
  bool _started = false; // ilk girişten sonra süre işler
  bool _levelDone = false;

  @override
  Color backgroundColor() => const Color(0xFF23262B);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await audio.preload();

    // Araç sınıfının sürüş hissi çarpanlarını uygula
    final ct = carType;
    tuning.maxSteerAngle *= ct.steerMul;
    tuning.tireGrip *= ct.gripMul;
    tuning.driveForce *= ct.driveMul;
    tuning.maxForwardSpeed *= ct.speedMul;
    tuning.maxReverseSpeed *= ct.speedMul;

    final built = buildLevel(level);
    spot = built.spot;
    _cones = built.cones;
    _movingCars = built.movingCars;
    _barriers = built.barriers;
    _cityCars = built.cityCars;
    _pedestrians = built.pedestrians;
    _coins = built.coins;
    _signal = built.signal;
    world.addAll(built.components);

    skidMarks = SkidMarks();
    world.add(skidMarks);

    car = Car(
      startPosition: level.carStart.clone(),
      startAngle: level.carStartAngle,
      type: ct,
    );
    world.add(car);

    // Partiküller en son eklenir → araçların üstünde çizilir
    particles = ParticleField();
    world.add(particles);

    status.value = level.hint;
    camera.viewfinder.position = level.carStart.clone();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!car.isMounted) return;
    _recoverIfEscaped();
    _applyInput(dt);
    _followCamera(dt);
    if (!_levelDone && !failed.value) {
      _checkParking(dt);
      if (_started) {
        elapsed.value += dt;
      }
    }

    audio.update(
      dt,
      speedRatio: (car.body.linearVelocity.length / tuning.maxForwardSpeed)
          .clamp(0.0, 1.0),
      throttle: car.throttleInput,
      skidIntensity: car.skidIntensity,
    );

    speedKmh.value = car.body.linearVelocity.length * 3.6;
    if (damageFlash.value > 0) {
      damageFlash.value = max(0, damageFlash.value - dt * 2.5);
    }
    if (_hitCooldown > 0) _hitCooldown -= dt;
  }

  Gear _lastGear = Gear.drive;

  void _applyInput(double dt) {
    // Bölüm bitti/başarısız → girişi dondur, aracı frenle (sürülemez)
    if (_levelDone || failed.value) {
      car.steerInput = 0;
      car.throttleInput = 0;
      car.brakeInput = 1;
      _gasLevel = 0;
      _brakeLevel = 0;
      return;
    }
    bool down(LogicalKeyboardKey k) => _pressedKeys.contains(k);

    // Direksiyon (dokunmatik + klavye)
    var steer = touchSteer;
    if (down(LogicalKeyboardKey.arrowLeft) || down(LogicalKeyboardKey.keyA)) {
      steer -= 1;
    }
    if (down(LogicalKeyboardKey.arrowRight) || down(LogicalKeyboardKey.keyD)) {
      steer += 1;
    }
    car.steerInput = steer.clamp(-1, 1);

    // Analog gaz/fren: pedala basınca rampayla artar, bırakınca azalır
    final gasPressed = touchGas ||
        down(LogicalKeyboardKey.arrowUp) ||
        down(LogicalKeyboardKey.keyW);
    final brakePressed = touchBrake ||
        down(LogicalKeyboardKey.space) ||
        down(LogicalKeyboardKey.arrowDown) ||
        down(LogicalKeyboardKey.keyS);
    final t = tuning;
    _gasLevel = gasPressed
        ? min(1.0, _gasLevel + dt * t.gasRampUp)
        : max(0.0, _gasLevel - dt * t.gasRampDown);
    _brakeLevel = brakePressed
        ? min(1.0, _brakeLevel + dt * t.brakeRampUp)
        : max(0.0, _brakeLevel - dt * t.brakeRampDown);

    // Vites yönü: D ileri · R geri · N/P çekiş yok
    final g = gear.value;
    // Vites değişince gaz rampasını sıfırla (ani tam-gaz fırlamasını önle)
    if (g != _lastGear) {
      _gasLevel = 0;
      _lastGear = g;
    }
    final dir = g == Gear.drive ? 1.0 : (g == Gear.reverse ? -1.0 : 0.0);
    car.throttleInput = dir * _gasLevel;
    car.neutral = g == Gear.neutral;
    // P = el freni (tam fren); değilse analog fren
    car.brakeInput = g == Gear.park ? 1.0 : _brakeLevel;

    // İlk girişte süre başlar + web autoplay engeli için sesler başlar
    if (steer != 0 || gasPressed || brakePressed) {
      _started = true;
      audio.ensureStarted();
    }
  }

  /// Araç arenayı delip kaçtıysa (tünelleme/NaN) güvenli başlangıca döndür.
  void _recoverIfEscaped() {
    final p = car.body.position;
    final hw = level.arena.x / 2 + 2.5, hh = level.arena.y / 2 + 2.5;
    if (!p.x.isFinite || !p.y.isFinite || p.x.abs() > hw || p.y.abs() > hh) {
      car.reset();
      camera.viewfinder.position = level.carStart.clone();
    }
  }

  void _followCamera(double dt) {
    final vel = car.body.linearVelocity;
    // Hız yönünde ileri bakış: sürücünün gittiği yeri gösterir
    final target = car.body.position + vel * tuning.cameraLookAhead;
    final pos = camera.viewfinder.position;
    final t = (dt * tuning.cameraFollowSpeed).clamp(0.0, 1.0);
    var next = pos + (target - pos) * t;
    if (_shake > 0) {
      _shake = max(0, _shake - dt * 4);
      next += Vector2(
        (_rng.nextDouble() - 0.5) * _shake,
        (_rng.nextDouble() - 0.5) * _shake,
      );
    }
    camera.viewfinder.position = next;

    // Hızlanınca hafifçe uzaklaş — hız hissi verir, görüş alanı açılır
    final desiredZoom = (tuning.baseZoom - vel.length * tuning.zoomOutPerSpeed)
        .clamp(tuning.baseZoom - tuning.maxZoomOut, tuning.baseZoom);
    final z = camera.viewfinder.zoom;
    camera.viewfinder.zoom = z + (desiredZoom - z) * (dt * 3).clamp(0.0, 1.0);
  }

  void _checkParking(double dt) {
    final fullyInside = spot.coversCarFully(car);
    final centerInside = spot.coversPoint(car.body.position);
    final aligned = spot.isAligned(car.body.angle);
    final stopped = car.body.linearVelocity.length < 0.25;

    if (fullyInside && aligned && stopped) {
      _parkTimer += dt;
      status.value = 'Hold still...';
      if (_parkTimer > 0.8) {
        _completeLevel();
      }
    } else {
      _parkTimer = 0;
      if (fullyInside && !aligned) {
        status.value = 'Straighten up';
      } else if (fullyInside) {
        status.value = 'Stop and wait';
      } else if (centerInside) {
        status.value = 'Pull fully in';
      } else {
        status.value = level.hint;
      }
    }
  }

  void _completeLevel() {
    _levelDone = true;
    parked.value = true;
    status.value = 'PARKED!';
    final stars = computeStars(
      damage: damage.value,
      time: elapsed.value,
      parTime: level.parTime,
    );
    earnedStars.value = stars;
    audio.playSuccess();
    particles.emitConfetti(spot.position);
    _haptic(HapticFeedback.mediumImpact);
    onComplete?.call(stars, coinsCollected.value, elapsed.value);
  }

  /// Coin toplandı (Car.beginContact → sensor). Başarıda hesaba geçer.
  void collectCoin(Coin coin) {
    if (coin.collected || _levelDone || failed.value) return;
    coin.collect();
    coinsCollected.value++;
    particles.emitConfetti(coin.body.position);
    _haptic(HapticFeedback.selectionClick);
  }

  /// Araç bir engele çarptığında [Car.beginContact] tarafından çağrılır.
  /// [at] çarpışma noktası (dünya koordinatı); yoksa araç merkezi kullanılır.
  void onCarHit(double impactSpeed, [Vector2? at]) {
    if (_levelDone || failed.value || _hitCooldown > 0 || impactSpeed < 0.5) {
      return;
    }
    _hitCooldown = 0.4;
    damage.value++;
    damageFlash.value = 1;
    _shake = min(1.2, 0.2 + impactSpeed * 0.12);
    audio.playCrash(impactSpeed);
    particles.emitCrash(at ?? car.body.position, impactSpeed);
    _haptic(impactSpeed > 3
        ? HapticFeedback.heavyImpact
        : HapticFeedback.lightImpact);
    // Can az: birkaç çarpma öldürür (sert darbe daha çok götürür)
    health.value = (health.value - (0.30 + impactSpeed * 0.07)).clamp(0.0, 1.0);
    if (health.value <= 0) _fail();
  }

  /// Yayaya çarpma — anında başarısız (şehir bölümlerinde ölümcül).
  void onPedestrianHit() {
    if (_levelDone || failed.value) return;
    damage.value++;
    damageFlash.value = 1;
    _shake = 1.2;
    audio.playCrash(4);
    particles.emitCrash(car.body.position, 4);
    health.value = 0;
    failed.value = true;
    status.value = 'HIT A PEDESTRIAN!';
    _haptic(HapticFeedback.heavyImpact);
  }

  void _fail() {
    failed.value = true;
    status.value = 'WRECKED!';
    _shake = 1.2;
  }

  /// Aynı leveli baştan başlatır (araç + tüm dinamik engeller sıfırlanır).
  void resetLevel() {
    car.reset();
    for (final c in _cones) {
      c.resetToStart();
    }
    for (final m in _movingCars) {
      m.resetToStart();
    }
    for (final b in _barriers) {
      b.resetToStart();
    }
    for (final c in _cityCars) {
      c.resetToStart();
    }
    for (final p in _pedestrians) {
      p.resetToStart();
    }
    for (final c in _coins) {
      c.resetToStart();
    }
    coinsCollected.value = 0;
    _signal?.reset();
    _lastGear = Gear.drive;
    _shake = 0;
    camera.viewfinder
      ..position = level.carStart.clone()
      ..zoom = tuning.baseZoom;
    touchSteer = 0;
    touchGas = false;
    touchBrake = false;
    gear.value = Gear.drive;
    _gasLevel = 0;
    _brakeLevel = 0;
    parked.value = false;
    _parkTimer = 0;
    _hitCooldown = 0;
    _started = false;
    _levelDone = false;
    damage.value = 0;
    damageFlash.value = 0;
    earnedStars.value = 0;
    elapsed.value = 0;
    health.value = 1;
    failed.value = false;
    status.value = level.hint;
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    _pressedKeys
      ..clear()
      ..addAll(keysPressed);
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyR) {
      resetLevel();
    }
    return KeyEventResult.handled;
  }

  @override
  void onRemove() {
    audio.dispose();
    super.onRemove();
  }
}
