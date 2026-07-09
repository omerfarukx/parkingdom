import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/car.dart' show drawCar;
import 'brand.dart';

/// Sinematik açılış ekranı: oyuncu aracı sahneye kayarak girip parlayan park
/// cebine yanaşır; park anında flaş + yıldızlar patlar, ardından başlık ve
/// slogan belirir. Animasyon bitince [onFinish] çağrılır ve kök ekran ana
/// menüye çapraz-geçiş yapar. Oyunun kimliğini ("park et") ilk saniyede anlatır.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  static const _bg = Color(0xFF0C0D10);
  static const _brand = Color(0xFF2F7BFF);

  // Sahne yerleşimi (tüm ekran oranı) — hem boyacı hem widget'lar kullanır.
  static const _spotFx = 0.5;
  static const _spotFy = 0.4;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onFinish();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _phase(double a, double b) =>
      ((_c.value - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // Park sonrası içerik girişleri
          final logoIn = Curves.easeOutBack.transform(_phase(0.5, 0.72));
          final titleIn = Curves.easeOutCubic.transform(_phase(0.52, 0.8));
          final tagIn = _phase(0.66, 0.88);
          // Bitişte tüm ekranı hafifçe soldur (menüye yumuşak geçiş)
          final fadeOut = 1 - _phase(0.9, 1.0);

          return Opacity(
            opacity: fadeOut,
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth, h = box.maxHeight;
                final spot = Offset(w * _spotFx, h * _spotFy);
                final pxPerM = h / 16;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Marka parıltılı taban
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(
                              _spotFx * 2 - 1, _spotFy * 2 - 1 - 0.05),
                          radius: 1.1,
                          colors: [
                            _brand.withValues(alpha: 0.16 + 0.10 * t),
                            _bg,
                          ],
                        ),
                      ),
                    ),
                    // Animasyonlu park sahnesi
                    CustomPaint(
                      painter: _ParkScene(
                        t: t,
                        spot: spot,
                        pxPerM: pxPerM,
                        brand: _brand,
                      ),
                    ),
                    // Yıldızlar (park üstünde patlar)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: spot.dy - pxPerM * 3.4,
                      child: _stars(),
                    ),
                    // Başlık kilidi (cebin altında belirir)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: spot.dy + pxPerM * 2.6,
                      child: Column(
                        children: [
                          _titleLockup(logoIn, titleIn),
                          const SizedBox(height: 12),
                          Opacity(
                            opacity: tagIn,
                            child: const Text(
                              'Thread the tightest lots. Nail every spot.',
                              style: TextStyle(
                                color: Color(0xFF9AA2AD),
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Alt yükleme çubuğu
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: h * 0.08,
                      child: Center(child: _loadingBar(w, t)),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _stars() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Builder(builder: (_) {
            final pop =
                Curves.elasticOut.transform(_phase(0.54 + i * 0.06, 0.9 + i * 0.02));
            return Transform.scale(
              scale: pop,
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: i == 1 ? 14 : 0, left: 5, right: 5),
                child: Icon(Icons.star_rounded,
                    color: const Color(0xFFFFC531),
                    size: i == 1 ? 46 : 38,
                    shadows: const [
                      Shadow(color: Color(0x99FFC531), blurRadius: 18)
                    ]),
              ),
            );
          }),
      ],
    );
  }

  Widget _titleLockup(double logoIn, double titleIn) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Transform.scale(
          scale: logoIn.clamp(0.0, 1.2),
          child: const BrandMark(size: 48),
        ),
        const SizedBox(width: 14),
        Opacity(
          opacity: titleIn,
          child: Transform.translate(
            offset: Offset((1 - titleIn) * 22, 0),
            child: Text(
              'PARKINGDOM',
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: 2 + (1 - titleIn) * 8,
                height: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _loadingBar(double w, double t) {
    final barW = (w * 0.32).clamp(160.0, 360.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: barW,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFF23262D),
            borderRadius: BorderRadius.circular(3),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: Curves.easeInOut.transform(t),
            child: Container(
              decoration: BoxDecoration(
                color: _brand,
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(color: _brand.withValues(alpha: 0.6), blurRadius: 8)
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Park sahnesi boyacısı: cep çizgileri + hedef parıltısı/flaş, lastik izleri,
/// yaklaşıp yanaşan araç, farlar ve park anındaki lastik dumanı.
class _ParkScene extends CustomPainter {
  _ParkScene({
    required this.t,
    required this.spot,
    required this.pxPerM,
    required this.brand,
  });

  final double t;
  final Offset spot;
  final double pxPerM;
  final Color brand;

  // Aracın park cebine giriş yolu (ekran koordinatı) — kübik bezier.
  List<Offset> _ctrl(Size s) => [
        Offset(-s.width * 0.22, s.height * 0.74), // sahne dışı sol-alt
        Offset(s.width * 0.30, s.height * 0.82),
        Offset(s.width * 0.54, s.height * 0.60),
        spot, // cep merkezi, yukarı bakar
      ];

  Offset _bez(List<Offset> p, double u) {
    final v = 1 - u;
    return p[0] * (v * v * v) +
        p[1] * (3 * v * v * u) +
        p[2] * (3 * v * u * u) +
        p[3] * (u * u * u);
  }

  Offset _tangent(List<Offset> p, double u) {
    final v = 1 - u;
    return (p[1] - p[0]) * (3 * v * v) +
        (p[2] - p[1]) * (6 * v * u) +
        (p[3] - p[2]) * (3 * u * u);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ctrl = _ctrl(size);
    // Araç ilerleme parametresi
    final drive = Curves.easeInOutCubic
        .transform(((t - 0.05) / (0.52 - 0.05)).clamp(0.0, 1.0));
    final parked = t >= 0.52;

    _paintSpot(canvas, drive, parked);
    _paintSkid(canvas, ctrl, drive);
    _paintFlash(canvas);
    _paintCar(canvas, ctrl, drive);
  }

  void _paintSpot(Canvas canvas, double drive, bool parked) {
    // Hedef parıltısı — araç yaklaştıkça güçlenir
    final glow = 0.28 + 0.5 * drive;
    final r = pxPerM * 3.2;
    canvas.drawCircle(
      spot,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          brand.withValues(alpha: 0.34 * glow),
          brand.withValues(alpha: 0.10 * glow),
          Colors.transparent,
        ], stops: const [
          0.0,
          0.5,
          1.0
        ]).createShader(Rect.fromCircle(center: spot, radius: r)),
    );

    // Park cebi çizgileri (dikey iki çizgi + dip) — imza motifi
    final halfW = pxPerM * 1.35;
    final len = pxPerM * 4.6;
    final top = spot.dy - len * 0.5;
    final bot = spot.dy + len * 0.5;
    final line = Paint()
      ..color = Color.lerp(const Color(0x33FFFFFF), brand, parked ? 0.8 : 0.3)!
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(spot.dx - halfW, top), Offset(spot.dx - halfW, bot), line);
    canvas.drawLine(Offset(spot.dx + halfW, top), Offset(spot.dx + halfW, bot), line);
    canvas.drawLine(Offset(spot.dx - halfW, top), Offset(spot.dx + halfW, top), line);
  }

  void _paintSkid(Canvas canvas, List<Offset> ctrl, double drive) {
    if (drive < 0.12) return;
    final p = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = pxPerM * 0.18
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // Son bölümdeki iki paralel iz
    for (final side in [-1.0, 1.0]) {
      final path = Path();
      var started = false;
      for (double u = 0.35; u <= drive; u += 0.02) {
        final pos = _bez(ctrl, u);
        final tan = _tangent(ctrl, u);
        final n = _perp(tan) * (side * pxPerM * 0.62);
        final pt = pos + n;
        if (!started) {
          path.moveTo(pt.dx, pt.dy);
          started = true;
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(path, p);
    }
  }

  void _paintFlash(Canvas canvas) {
    final f = (1 - ((t - 0.5) / 0.22)).clamp(0.0, 1.0);
    if (t < 0.5 || f <= 0) return;
    final r = pxPerM * 4.5;
    canvas.drawCircle(
      spot,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: 0.5 * f),
          brand.withValues(alpha: 0.25 * f),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: spot, radius: r)),
    );
  }

  void _paintCar(Canvas canvas, List<Offset> ctrl, double drive) {
    final pos = _bez(ctrl, drive);
    var tan = _tangent(ctrl, drive);
    if (tan.distance < 0.001) tan = const Offset(0, -1);
    var angle = math.atan2(tan.dx, -tan.dy);
    // Son %15'te düz yukarıya oturt
    if (drive > 0.85) {
      final k = (drive - 0.85) / 0.15;
      angle = _lerpAngle(angle, 0, Curves.easeOut.transform(k));
    }

    // Farlar (gidiş yönünde parıltı) — park bitene kadar
    if (drive < 0.995) {
      final fwd = Offset(math.sin(angle), -math.cos(angle));
      final hc = pos + fwd * pxPerM * 2.2;
      canvas.drawCircle(
        hc,
        pxPerM * 1.6,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0x3AFFF4D0),
            const Color(0x00FFF4D0),
          ]).createShader(Rect.fromCircle(center: hc, radius: pxPerM * 1.6)),
      );
    }

    // Park anı lastik dumanı
    if (drive > 0.9) {
      final s = (drive - 0.9) / 0.1;
      final smoke = Paint()..color = Colors.white.withValues(alpha: 0.14 * (1 - s));
      final side = Offset(math.cos(angle), math.sin(angle));
      for (final d in [-1.0, 1.0]) {
        canvas.drawCircle(pos + side * (d * pxPerM * 0.7),
            pxPerM * (0.6 + s * 0.8), smoke);
      }
    }

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);
    canvas.scale(pxPerM);
    drawCar(
      canvas,
      color: brand,
      width: 1.8,
      length: 4.0,
      spriteKey: 'car_sedan.png',
      tint: brand,
      brakeLights: drive > 0.8,
    );
    canvas.restore();
  }

  Offset _perp(Offset v) {
    final d = v.distance;
    if (d < 1e-6) return Offset.zero;
    return Offset(-v.dy / d, v.dx / d);
  }

  double _lerpAngle(double a, double b, double k) {
    var diff = (b - a) % (2 * math.pi);
    if (diff > math.pi) diff -= 2 * math.pi;
    if (diff < -math.pi) diff += 2 * math.pi;
    return a + diff * k;
  }

  @override
  bool shouldRepaint(_ParkScene old) => old.t != t;
}
