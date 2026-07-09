import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/car.dart' show drawCar;
import '../game/car_types.dart';
import '../game/level.dart';
import '../game/progress.dart';
import 'brand.dart';
import 'level_select.dart' show showGameSettings;

/// Oyunun açılış / ana menü ekranı. Animasyonlu bir otopark sahnesi:
/// kayan asfalt zemin + arka planda cruise eden trafik, spot ışığı altında
/// "showroom" turntable'ında dönen kahraman araç, güçlü başlık kilidi ve
/// büyük CTA'lar (Devam / Bölümler / Ayarlar).
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    required this.progress,
    required this.onPlay,
    required this.onLevels,
  });

  final Progress progress;

  /// Doğrudan oynanacak level (Devam/Başla).
  final void Function(int levelIndex) onPlay;

  /// Bölüm seçim ekranını açar.
  final VoidCallback onLevels;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with TickerProviderStateMixin {
  // Sürekli dönen ortam animasyonu (trafik + turntable + araç sallanması).
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  static const _bg = Color(0xFF0C0D10);
  static const _panel = Color(0xFF15171C);
  static const _stroke = Color(0xFF23262D);
  static const _muted = Color(0xFF808792);
  static const _yellow = Color(0xFFFFC531);
  static const _brand = Color(0xFF2F7BFF);

  Progress get progress => widget.progress;

  /// Devam edilecek bölüm: ilk açık-ve-bitmemiş; yoksa son bölüm.
  int get _continueIndex {
    for (var i = 0; i < levelCount; i++) {
      if (progress.isUnlocked(i) && !progress.isCompleted(i)) return i;
    }
    return levelCount - 1;
  }

  /// Oyuncu daha önce hiç bölüm bitirdi mi? (Devam vs Başla etiketleri için.)
  bool get _hasProgress => progress.totalStars > 0;

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    await showGameSettings(context, progress);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final playIndex = _continueIndex;
    final heroTier = carTierFor(playIndex);
    final heroCar = carTypes[heroTier];
    final accent = heroCar.accent;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1) Marka parıltılı taban gradyanı
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.55, -0.2),
                radius: 1.3,
                colors: [accent.withValues(alpha: 0.14), _bg],
              ),
            ),
          ),
          // 2) Animasyonlu otopark sahnesi (zemin + trafik)
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ambient,
                builder: (_, _) => CustomPaint(
                  painter: _AmbientScene(t: _ambient.value, accent: accent),
                ),
              ),
            ),
          ),
          // 3) Soldan gelen okunabilirlik gölgesi (metin için)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xE60C0D10), Color(0x000C0D10)],
                  stops: [0.02, 0.62],
                ),
              ),
            ),
          ),
          // 4) İçerik
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: _leftColumn(playIndex, heroTier, heroCar, accent),
                  ),
                  Expanded(
                    flex: 5,
                    child: _heroShowcase(heroCar, heroTier, accent),
                  ),
                ],
              ),
            ),
          ),
          // 5) Üst-sağ: durum çipleri + ayarlar
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 20, 0),
                child: _topChips(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Üst-sağ durum çipleri ---
  Widget _topChips() {
    return Row(
      children: [
        _chip(
          const Icon(Icons.monetization_on_rounded,
              color: Color(0xFFFFD23F), size: 18),
          '${progress.coins}',
        ),
        const SizedBox(width: 10),
        _chip(
          const Icon(Icons.star_rounded, color: _yellow, size: 18),
          '${progress.totalStars}',
          sub: ' / ${levelCount * 3}',
        ),
        const SizedBox(width: 10),
        Material(
          color: _panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: const BorderSide(color: _stroke),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: _openSettings,
            child: const Padding(
              padding: EdgeInsets.all(9),
              child:
                  Icon(Icons.settings_rounded, color: Colors.white70, size: 20),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(Widget icon, String value, {String? sub}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 6),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
          if (sub != null)
            Text(sub, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    );
  }

  // --- Sol sütun: başlık + etiket + CTA'lar ---
  Widget _leftColumn(
      int playIndex, int heroTier, CarType heroCar, Color accent) {
    return _Entrance(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rozet
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _brand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: _brand.withValues(alpha: 0.4)),
            ),
            child: const Text('150 LEVELS · 5 CAR CLASSES',
                style: TextStyle(
                    color: Color(0xFF9CC2FF),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2)),
          ),
          const SizedBox(height: 16),
          // Logo + wordmark
          Row(
            children: [
              const BrandMark(size: 58),
              const SizedBox(width: 16),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: const Text('PARKINGDOM',
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 54,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                          height: 1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Rule every spot. Claim the crown.',
              style: TextStyle(
                  color: _muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3)),
          const SizedBox(height: 26),
          // Ana CTA
          _PlayButton(
            accent: _brand,
            label: _hasProgress ? 'CONTINUE' : 'START GAME',
            sub: 'Level ${playIndex + 1} · Floor ${heroTier + 1} · ${heroCar.name}',
            onTap: () => widget.onPlay(playIndex),
          ),
          const SizedBox(height: 12),
          // İkincil butonlar
          Row(
            children: [
              _SecondaryButton(
                icon: Icons.grid_view_rounded,
                label: 'LEVELS',
                onTap: widget.onLevels,
              ),
              const SizedBox(width: 12),
              _SecondaryButton(
                icon: Icons.settings_rounded,
                label: 'SETTINGS',
                onTap: _openSettings,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Sağ: kahraman araç showroom'u ---
  Widget _heroShowcase(CarType car, int tier, Color accent) {
    return GestureDetector(
      onTap: widget.onLevels,
      child: LayoutBuilder(
        builder: (context, c) {
          final side = math.min(c.maxWidth, c.maxHeight);
          return Center(
            child: SizedBox(
              width: side,
              height: side,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Turntable ışık süpürmesi + spot
                  AnimatedBuilder(
                    animation: _ambient,
                    builder: (_, _) => CustomPaint(
                      size: Size.square(side),
                      painter: _Turntable(t: _ambient.value, accent: accent),
                    ),
                  ),
                  // Sallanan araç
                  AnimatedBuilder(
                    animation: _ambient,
                    builder: (_, child) {
                      final bob =
                          math.sin(_ambient.value * math.pi * 2) * 5.0;
                      return Transform.translate(
                        offset: Offset(0, bob),
                        child: child,
                      );
                    },
                    child: SizedBox(
                      width: side * 0.5,
                      height: side * 0.62,
                      child: CustomPaint(painter: _HeroCar(car)),
                    ),
                  ),
                  // Alt etiket
                  Positioned(
                    bottom: side * 0.05,
                    child: Column(
                      children: [
                        Text('FLOOR ${tier + 1}',
                            style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 3)),
                        Text(car.name.toUpperCase(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1)),
                        const SizedBox(height: 4),
                        const Text('TAP TO CHANGE CAR',
                            style: TextStyle(
                                color: _muted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Sol içeriği için tek seferlik fade + kaydırma girişi.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset((1 - v) * -24, 0), child: child),
      ),
      child: child,
    );
  }
}

/// Büyük birincil oyna butonu.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.accent,
    required this.label,
    required this.sub,
    required this.onTap,
  });

  final Color accent;
  final String label;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(colors: [
              accent,
              Color.lerp(accent, Colors.black, 0.28)!,
            ]),
            boxShadow: [
              BoxShadow(
                  color: accent.withValues(alpha: 0.5),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: const Offset(0, 6))
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          letterSpacing: 0.5)),
                  const SizedBox(height: 3),
                  Text(sub,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// İkincil (outline panel) buton.
class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF15171C),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFF23262D)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: 19),
              const SizedBox(width: 9),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Animasyonlu arka plan: kayan otopark cepleri + cruise eden trafik.
class _AmbientScene extends CustomPainter {
  _AmbientScene({required this.t, required this.accent});
  final double t;
  final Color accent;

  // Trafik şeritleri: y oranı, yön (+1 sağ/-1 sol), hız, sprite/renk, boyut, faz
  static const _lanes = <_Lane>[
    _Lane(0.24, 1, 0.55, 'ai_taxi.png', Color(0xFFF4B400), 4.0, 1.8, 0.0),
    _Lane(0.55, -1, 0.75, 'ai_police.png', Color(0xFF2C3A4A), 4.3, 1.85, 0.45),
    _Lane(0.82, 1, 0.42, 'ai_minitruck.png', Color(0xFF8D6E63), 4.6, 1.9, 0.7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _paintFloor(canvas, size);
    // Trafik hafif soluk (metni bastırmasın)
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
    for (final lane in _lanes) {
      _paintCar(canvas, size, lane);
    }
    canvas.restore();
  }

  void _paintFloor(Canvas canvas, Size size) {
    // Yavaşça kayan dikey park cebi çizgileri (imza motifi)
    final p = Paint()
      ..color = const Color(0x0AFFFFFF)
      ..strokeWidth = 2;
    const spacing = 96.0;
    final shift = (t * spacing) % spacing;
    for (double x = -shift; x < size.width + spacing; x += spacing) {
      canvas.drawLine(Offset(x, size.height * 0.14),
          Offset(x, size.height * 0.30), p);
      canvas.drawLine(Offset(x, size.height * 0.70),
          Offset(x, size.height * 0.94), p);
    }
    // Üst ve alt cep dip çizgileri
    final band = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.14),
        Offset(size.width, size.height * 0.14), band);
    canvas.drawLine(Offset(0, size.height * 0.94),
        Offset(size.width, size.height * 0.94), band);
  }

  void _paintCar(Canvas canvas, Size size, _Lane lane) {
    const pxPerM = 15.0;
    const margin = 140.0;
    final span = size.width + margin * 2;
    final prog = (t * lane.speed + lane.phase) % 1.0;
    final x = lane.dir > 0 ? -margin + prog * span : size.width + margin - prog * span;
    final y = size.height * lane.y;

    // Far parıltısı (gidiş yönünde)
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0x33FFF3C0),
        const Color(0x00FFF3C0),
      ]).createShader(Rect.fromCircle(
          center: Offset(x + lane.dir * lane.length * pxPerM * 0.6, y),
          radius: 46));
    canvas.drawCircle(
        Offset(x + lane.dir * lane.length * pxPerM * 0.6, y), 46, glow);

    canvas.save();
    canvas.translate(x, y);
    // drawCar yukarı bakar (yerel -y). Sağa gitmek için +90°, sola için -90°.
    canvas.rotate(lane.dir > 0 ? math.pi / 2 : -math.pi / 2);
    canvas.scale(pxPerM);
    drawCar(
      canvas,
      color: lane.color,
      width: lane.width,
      length: lane.length,
      spriteKey: lane.sprite,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AmbientScene old) => old.t != t || old.accent != accent;
}

class _Lane {
  const _Lane(this.y, this.dir, this.speed, this.sprite, this.color, this.length,
      this.width, this.phase);
  final double y; // ekran yüksekliği oranı
  final int dir; // +1 sağ, -1 sol
  final double speed;
  final String sprite;
  final Color color;
  final double length;
  final double width;
  final double phase;
}

/// Showroom turntable: dönen ışık süpürmesi + zemin spot ışığı + araç gölgesi.
class _Turntable extends CustomPainter {
  _Turntable({required this.t, required this.accent});
  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // Zemin spot halkası
    final spot = Paint()
      ..shader = RadialGradient(colors: [
        accent.withValues(alpha: 0.30),
        accent.withValues(alpha: 0.05),
        Colors.transparent,
      ], stops: const [
        0.0,
        0.55,
        1.0
      ]).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, spot);

    // Dönen ışık süpürmesi (conic)
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * math.pi * 2);
    final sweep = Paint()
      ..shader = SweepGradient(colors: [
        accent.withValues(alpha: 0.0),
        accent.withValues(alpha: 0.22),
        accent.withValues(alpha: 0.0),
        accent.withValues(alpha: 0.0),
      ], stops: const [
        0.0,
        0.08,
        0.24,
        1.0
      ]).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawCircle(Offset.zero, r * 0.98, sweep);
    canvas.restore();

    // Araç altı elips gölge
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(c.dx, c.dy + r * 0.30),
          width: r * 0.7,
          height: r * 0.22),
      shadow,
    );
  }

  @override
  bool shouldRepaint(_Turntable old) => old.t != t || old.accent != accent;
}

/// Kahraman aracı büyük ve dik (hafif eğik) çizer.
class _HeroCar extends CustomPainter {
  _HeroCar(this.car);
  final CarType car;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final s = math.min(size.width / (car.width + 0.8),
        size.height / (car.length + 0.8));
    canvas.scale(s);
    // Hafif dinamik eğim
    canvas.rotate(-0.06);
    drawCar(
      canvas,
      color: car.color,
      width: car.width,
      length: car.length,
      style: car.style,
      spriteKey: car.sprite,
    );
  }

  @override
  bool shouldRepaint(_HeroCar old) => old.car != car;
}
