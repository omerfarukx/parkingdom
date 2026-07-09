import 'dart:ui';

import 'package:flame/components.dart';

/// Lastik kayınca zemine bırakılan, zamanla solan izler.
class SkidMarks extends Component {
  static const int _maxSegments = 1400;
  static const double _life = 8.0; // saniye

  final List<_Segment> _segments = [];

  void addSegment(Vector2 from, Vector2 to) {
    // Çok kısa parçaları atla (durağan titreşim)
    if (from.distanceToSquared(to) < 0.0004) return;
    _segments.add(_Segment(Offset(from.x, from.y), Offset(to.x, to.y), _life));
    if (_segments.length > _maxSegments) {
      _segments.removeAt(0);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    for (final s in _segments) {
      s.remaining -= dt;
    }
    _segments.removeWhere((s) => s.remaining <= 0);
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()
      ..strokeWidth = 0.30
      ..strokeCap = StrokeCap.round;
    for (final s in _segments) {
      // Taze iz koyu başlar, ömrünün son yarısında doğrusal solar
      final t = s.remaining / _life;
      final alpha = 0.42 * (t < 0.5 ? t * 2 : 1.0);
      paint.color = Color.fromRGBO(10, 10, 12, alpha);
      canvas.drawLine(s.from, s.to, paint);
    }
  }
}

class _Segment {
  _Segment(this.from, this.to, this.remaining);

  final Offset from;
  final Offset to;
  double remaining;
}
