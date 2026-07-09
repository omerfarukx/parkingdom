import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

/// Hafif partikül alanı: lastik dumanı, egzoz, çarpışma kıvılcımı/parçası
/// ve park başarı konfetisi. Tek bileşen, kapasite sınırlı — Flame'in
/// particle sistemine gerek bırakmayacak kadar basit ihtiyaçlar için.
class ParticleField extends Component {
  static const int _maxParticles = 500;

  final List<_P> _ps = [];
  final Random _rng = Random();

  double _rand(double a, double b) => a + _rng.nextDouble() * (b - a);

  void _add(_P p) {
    if (_ps.length >= _maxParticles) _ps.removeAt(0);
    _ps.add(p);
  }

  /// Kayan lastikten yükselen gri duman kabarcığı.
  void emitSmoke(Vector2 pos) {
    _add(_P(
      pos: Offset(pos.x + _rand(-0.1, 0.1), pos.y + _rand(-0.1, 0.1)),
      vel: Offset(_rand(-0.5, 0.5), _rand(-0.5, 0.5)),
      life: _rand(0.5, 0.9),
      size: _rand(0.14, 0.22),
      growth: 1.1,
      drag: 2.5,
      color: const Color(0x3EBDBDBD),
    ));
  }

  /// Sert kalkışta egzozdan çıkan koyu duman.
  void emitExhaust(Vector2 pos, Vector2 dir) {
    _add(_P(
      pos: Offset(pos.x, pos.y),
      vel: Offset(dir.x, dir.y) * _rand(0.8, 1.4) +
          Offset(_rand(-0.3, 0.3), _rand(-0.3, 0.3)),
      life: _rand(0.35, 0.6),
      size: _rand(0.09, 0.14),
      growth: 0.7,
      drag: 2.0,
      color: const Color(0x30616161),
    ));
  }

  /// Çarpışma: kıvılcımlar + koyu parçalar + toz bulutu.
  void emitCrash(Vector2 at, double impactSpeed) {
    final n = (8 + impactSpeed * 2).clamp(8, 22).toInt();
    for (var i = 0; i < n; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      final speed = _rand(3, 8) * (0.6 + impactSpeed * 0.06);
      _add(_P(
        pos: Offset(at.x, at.y),
        vel: Offset(cos(a), sin(a)) * speed,
        life: _rand(0.15, 0.45),
        size: _rand(0.05, 0.09),
        drag: 1.5,
        color: Color.lerp(const Color(0xFFFFF59D), const Color(0xFFFF9800),
            _rng.nextDouble())!,
      ));
    }
    for (var i = 0; i < 6; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      _add(_P(
        pos: Offset(at.x, at.y),
        vel: Offset(cos(a), sin(a)) * _rand(1, 4),
        life: _rand(0.5, 1.0),
        size: _rand(0.07, 0.14),
        drag: 3.0,
        spin: _rand(-12, 12),
        rect: true,
        color: const Color(0xFF37474F),
      ));
    }
    for (var i = 0; i < 4; i++) {
      _add(_P(
        pos: Offset(at.x + _rand(-0.3, 0.3), at.y + _rand(-0.3, 0.3)),
        vel: Offset(_rand(-0.8, 0.8), _rand(-0.8, 0.8)),
        life: _rand(0.4, 0.8),
        size: _rand(0.2, 0.35),
        growth: 1.4,
        drag: 2.0,
        color: const Color(0x2E9E9E9E),
      ));
    }
  }

  /// Park başarısı: park yerinden saçılan renkli konfeti.
  void emitConfetti(Vector2 center) {
    const palette = [
      Color(0xFFFFD54F),
      Color(0xFF4FC3F7),
      Color(0xFF81C784),
      Color(0xFFE57373),
      Color(0xFFBA68C8),
      Color(0xFFFFB74D),
    ];
    for (var i = 0; i < 54; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      _add(_P(
        pos: Offset(center.x + _rand(-0.6, 0.6), center.y + _rand(-0.6, 0.6)),
        vel: Offset(cos(a), sin(a)) * _rand(2, 7),
        life: _rand(0.9, 1.7),
        size: _rand(0.09, 0.15),
        drag: 2.2,
        spin: _rand(-10, 10),
        rect: true,
        color: palette[_rng.nextInt(palette.length)],
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    for (var i = _ps.length - 1; i >= 0; i--) {
      final p = _ps[i];
      p.life -= dt;
      if (p.life <= 0) {
        _ps.removeAt(i);
        continue;
      }
      p.pos += p.vel * dt;
      final k = exp(-p.drag * dt);
      p.vel = p.vel * k;
      p.size += p.growth * dt;
      p.angle += p.spin * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint();
    for (final p in _ps) {
      final frac = (p.life / p.maxLife).clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: p.color.a * frac);
      if (p.rect) {
        canvas.save();
        canvas.translate(p.pos.dx, p.pos.dy);
        canvas.rotate(p.angle);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(p.pos, p.size, paint);
      }
    }
  }
}

class _P {
  _P({
    required this.pos,
    required this.vel,
    required this.life,
    required this.size,
    required this.color,
    this.growth = 0,
    this.drag = 0,
    this.spin = 0,
    this.rect = false,
  })  : maxLife = life,
        angle = 0;

  Offset pos;
  Offset vel;
  double life;
  final double maxLife;
  double size;
  final double growth;
  final double drag;
  final double spin;
  double angle;
  final bool rect;
  final Color color;
}
