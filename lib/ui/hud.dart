import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/parking_game.dart';

/// Oyun üstü arayüz — profesyonel HUD: sade üst çubuk (duraklat + durum +
/// göstergeler), duraklat menüsü, çıkış onayı, dokunmatik kontroller,
/// başarı/başarısız kartları.
class Hud extends StatefulWidget {
  const Hud({super.key, required this.game});

  final ParkingGame game;

  @override
  State<Hud> createState() => _HudState();
}

class _HudState extends State<Hud> with WidgetsBindingObserver {
  bool _paused = false;
  bool _confirmQuit = false;
  bool _showTuning = false; // yalnız debug

  ParkingGame get game => widget.game;
  Color get accent => game.carType.accent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return; // menüden Devam ile sürülür
    // Arka plan/çağrı: sesi sustur, oyunu duraklat (terminal değilse)
    game.audio.setSuspended(true);
    if (!_paused && !game.parked.value && !game.failed.value) _pause();
  }

  void _pause() {
    if (_paused || game.parked.value || game.failed.value) return;
    game
      ..pauseEngine()
      ..touchGas = false
      ..touchBrake = false
      ..touchSteer = 0;
    setState(() => _paused = true);
  }

  void _resume() {
    game.resumeEngine();
    game.audio.setSuspended(false);
    setState(() {
      _paused = false;
      _confirmQuit = false;
    });
  }

  void _restart() {
    game.resetLevel();
    _resume();
  }

  void _quit() {
    game.resumeEngine();
    game.onRequestMenu?.call();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 660;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_confirmQuit) {
          setState(() => _confirmQuit = false);
        } else if (_paused) {
          _resume();
        } else if (game.parked.value || game.failed.value) {
          game.onRequestMenu?.call(); // kartta geri → menü
        } else {
          _pause();
        }
      },
      child: Stack(
        // expand: park/fail anında kontroller SizedBox.shrink olunca Stack'in
        // 0×0'a çökmesini önler (yoksa başarı/başarısız kartı görünmez).
        fit: StackFit.expand,
        children: [
          // Çarpışma flaşı — kırmızı kenar parlaması
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: game.damageFlash,
              builder: (_, flash, _) => IgnorePointer(
                child: flash <= 0
                    ? const SizedBox.shrink()
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.red.withValues(alpha: 0.5 * flash),
                            width: 14,
                          ),
                        ),
                      ),
              ),
            ),
          ),

          _TopBar(
            game: game,
            compact: compact,
            onPause: _pause,
            debugTuneToggle:
                kDebugMode ? () => setState(() => _showTuning = !_showTuning) : null,
            tuneOn: _showTuning,
          ),

          if (kDebugMode && _showTuning)
            Positioned(right: 12, top: 64, bottom: 150, child: _TuningPanel(game: game)),

          // Kontroller — duraklı/bitti değilken
          if (!_paused)
            ValueListenableBuilder<bool>(
              valueListenable: game.parked,
              builder: (_, parked, _) => ValueListenableBuilder<bool>(
                valueListenable: game.failed,
                builder: (_, failed, _) => (parked || failed)
                    ? const SizedBox.shrink()
                    : _Controls(game: game, compact: compact),
              ),
            ),

          // Başarı kartı
          _CardLayer(
            listenable: game.parked,
            builder: () => _SuccessCard(game: game, accent: accent),
          ),

          // Başarısız kartı
          _CardLayer(
            listenable: game.failed,
            builder: () => _FailCard(game: game, accent: accent),
          ),

          // Duraklat menüsü
          if (_paused && !_confirmQuit)
            _Overlay(
              child: _PauseMenu(
                game: game,
                accent: accent,
                onResume: _resume,
                onRestart: _restart,
                onQuit: () => setState(() => _confirmQuit = true),
              ),
            ),

          // Çıkış onayı
          if (_confirmQuit)
            _Overlay(
              child: _ConfirmCard(
                accent: accent,
                title: 'Return to menu?',
                message: "You'll lose this run. The level restarts.",
                cancelLabel: 'Keep Playing',
                confirmLabel: 'Quit',
                onCancel: () => setState(() => _confirmQuit = false),
                onConfirm: _quit,
              ),
            ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  ÜST ÇUBUK
// ===========================================================================

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.game,
    required this.compact,
    required this.onPause,
    required this.tuneOn,
    this.debugTuneToggle,
  });

  final ParkingGame game;
  final bool compact;
  final VoidCallback onPause;
  final bool tuneOn;
  final VoidCallback? debugTuneToggle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RoundButton(icon: Icons.pause_rounded, onTap: onPause),
              const SizedBox(width: 8),
              // Durum / hedef metni
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: game.status,
                  builder: (_, text, _) => _StatusPill(text: text, accent: game.carType.accent),
                ),
              ),
              const SizedBox(width: 8),
              _StatCluster(game: game, compact: compact),
              if (debugTuneToggle != null) ...[
                const SizedBox(width: 8),
                _RoundButton(
                  icon: Icons.tune,
                  active: tuneOn,
                  onTap: debugTuneToggle!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.accent});
  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xE014171C),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.35), width: 1),
        ),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Sağ üst: süre · hız · can — tek düzenli panel.
class _StatCluster extends StatelessWidget {
  const _StatCluster({required this.game, required this.compact});
  final ParkingGame game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xE014171C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          _Stat(
            icon: Icons.timer_outlined,
            listenable: game.elapsed,
            format: (v) => '${(v as double).toStringAsFixed(1)}s',
          ),
          _divider(),
          // Coin sayacı
          const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFD23F), size: 15),
          const SizedBox(width: 5),
          ValueListenableBuilder<int>(
            valueListenable: game.coinsCollected,
            builder: (_, c, _) => Text(
              '$c',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _divider(),
          // Can — segmentli göstergeler (oyun hissi)
          const Icon(Icons.favorite_rounded, color: Color(0xFFFF5470), size: 15),
          const SizedBox(width: 7),
          ValueListenableBuilder<double>(
            valueListenable: game.health,
            builder: (_, hp, _) {
              final col = Color.lerp(
                  const Color(0xFFFF3B4E), const Color(0xFF34D67A), hp)!;
              return Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Container(
                      width: compact ? 7 : 10,
                      height: 12,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: hp * 5 > i ? col : const Color(0xFF33383F),
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: hp * 5 > i
                            ? [BoxShadow(color: col.withValues(alpha: 0.5), blurRadius: 5)]
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 18,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        color: Colors.white12,
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.listenable, required this.format});
  final IconData icon;
  final ValueListenable<Object?> listenable;
  final String Function(Object?) format;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white54, size: 15),
        const SizedBox(width: 5),
        ValueListenableBuilder<Object?>(
          valueListenable: listenable,
          builder: (_, v, _) => Text(
            format(v),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
//  KONTROLLER (direksiyon · pedallar · vites)
// ===========================================================================

class _Controls extends StatelessWidget {
  const _Controls({required this.game, required this.compact});
  final ParkingGame game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wheel = (size.shortestSide * 0.42).clamp(128.0, 168.0);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              compact ? 14 : 22, 0, compact ? 14 : 22, compact ? 14 : 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _SteeringWheel(
                size: wheel.toDouble(),
                accent: game.carType.accent,
                onChanged: (v) => game.touchSteer = v,
              ),
              const Spacer(),
              _GearSelector(game: game),
              SizedBox(width: compact ? 12 : 18),
              _Pedal(
                label: 'BRAKE',
                accent: const Color(0xFFE0453C),
                gas: false,
                width: compact ? 66 : 78,
                height: compact ? 92 : 106,
                onChanged: (p) => game.touchBrake = p,
              ),
              const SizedBox(width: 12),
              _Pedal(
                label: 'GAS',
                accent: const Color(0xFF27C46A),
                gas: true,
                width: compact ? 54 : 62,
                height: compact ? 110 : 126,
                onChanged: (p) => game.touchGas = p,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sürüklenerek döndürülen, bırakınca yayla merkeze dönen direksiyon simidi.
class _SteeringWheel extends StatefulWidget {
  const _SteeringWheel({
    required this.onChanged,
    required this.accent,
    this.size = 160,
  });

  final void Function(double value) onChanged;
  final Color accent;
  final double size;

  @override
  State<_SteeringWheel> createState() => _SteeringWheelState();
}

class _SteeringWheelState extends State<_SteeringWheel>
    with SingleTickerProviderStateMixin {
  static const double maxAngle = 2.4;

  double _angle = 0;
  double? _lastPointerAngle;
  double _releaseFrom = 0;
  bool _held = false;
  late final AnimationController _spring;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        setState(() {
          _angle = _releaseFrom * (1 - Curves.easeOutCubic.transform(_spring.value));
        });
        widget.onChanged(_angle / maxAngle);
      });
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  double _pointerAngle(Offset local) {
    final c = widget.size / 2;
    return math.atan2(local.dy - c, local.dx - c);
  }

  void _onStart(DragStartDetails d) {
    _spring.stop();
    setState(() => _held = true);
    _lastPointerAngle = _pointerAngle(d.localPosition);
  }

  void _onUpdate(DragUpdateDetails d) {
    final a = _pointerAngle(d.localPosition);
    final last = _lastPointerAngle;
    _lastPointerAngle = a;
    if (last == null) return;
    var delta = a - last;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;
    setState(() => _angle = (_angle + delta).clamp(-maxAngle, maxAngle));
    widget.onChanged(_angle / maxAngle);
  }

  void _onEnd() {
    _lastPointerAngle = null;
    _releaseFrom = _angle;
    setState(() => _held = false);
    _spring.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: _onStart,
      onPanUpdate: _onUpdate,
      onPanEnd: (_) => _onEnd(),
      onPanCancel: _onEnd,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _WheelPainter(angle: _angle, accent: widget.accent, held: _held),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.angle, required this.accent, required this.held});

  final double angle;
  final Color accent;
  final bool held;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final rimR = r * 0.82; // jant merkez yarıçapı
    final rimW = r * 0.26; // jant kalınlığı

    // Zemin gölge (yumuşak, sabit)
    canvas.drawCircle(c + Offset(0, r * 0.05), r * 0.9,
        Paint()..color = Colors.black.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));

    // Tutulunca accent hâlesi
    if (held) {
      canvas.drawCircle(
        c,
        r * 0.98,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.10
          ..color = accent.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);

    final rimRect = Rect.fromCircle(center: Offset.zero, radius: rimR);

    // Jant — dikey ışık gradyanı (metalik 3B): üst açık, alt koyu
    canvas.drawCircle(
      Offset.zero,
      rimR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimW
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF525C68), Color(0xFF2A313A), Color(0xFF1B2027)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rimRect),
    );
    // Jant üst kenar parlaması (spekular)
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: rimR + rimW * 0.32),
      math.pi * 1.15,
      math.pi * 0.7,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    // İç/dış ince kontur
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.black.withValues(alpha: 0.5);
    canvas.drawCircle(Offset.zero, rimR + rimW / 2, edge);
    canvas.drawCircle(Offset.zero, rimR - rimW / 2, edge);

    // Kollar (sol/sağ/alt) — hafif gradyan
    for (final a in [0.0, math.pi, math.pi / 2]) {
      canvas.save();
      canvas.rotate(a);
      final sr = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(r * 0.4, 0), width: r * 0.7, height: r * 0.17),
        Radius.circular(r * 0.08),
      );
      canvas.drawRRect(
        sr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3C4550), Color(0xFF232A32)],
          ).createShader(sr.outerRect),
      );
      canvas.restore();
    }

    // Göbek — metalik + accent halka
    canvas.drawCircle(
      Offset.zero,
      r * 0.26,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3E4753), Color(0xFF1E242B)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.26)),
    );
    canvas.drawCircle(
      Offset.zero,
      r * 0.26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent.withValues(alpha: 0.85),
    );
    // Göbek "P" (park) rozet
    final tp = TextPainter(
      text: TextSpan(
        text: 'P',
        style: TextStyle(
          color: accent,
          fontSize: r * 0.28,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));

    // Üst işaret (accent) — dönüşü okumayı kolaylaştırır
    canvas.drawCircle(Offset(0, -rimR), r * 0.05,
        Paint()..color = accent);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.angle != angle || old.held != held || old.accent != accent;
}

/// P·R·N·D otomatik vites shifter. Aktif konum renkli vurgulanır. P = el freni.
class _GearSelector extends StatelessWidget {
  const _GearSelector({required this.game});

  final ParkingGame game;

  static const _defs = <(Gear, String, Color)>[
    (Gear.park, 'P', Color(0xFF9AA3AE)),
    (Gear.reverse, 'R', Color(0xFFE74C3C)),
    (Gear.neutral, 'N', Color(0xFFF0B429)),
    (Gear.drive, 'D', Color(0xFF2ECC71)),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Gear>(
      valueListenable: game.gear,
      builder: (_, current, _) => Container(
        decoration: BoxDecoration(
          color: const Color(0xE014171C),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (g, label, color) in _defs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: _gearCell(label, current == g, color,
                    () => game.gear.value = g),
              ),
          ],
        ),
      ),
    );
  }

  Widget _gearCell(String label, bool active, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        width: 44,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 10)]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.white30,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

/// Gerçek araç pedalı: metal montaj + kauçuk ped (grip çizgileri). Gaz dar/uzun
/// (dikey ribler), fren geniş (çapraz ribler). Basılınca ped çöker.
class _Pedal extends StatefulWidget {
  const _Pedal({
    required this.label,
    required this.accent,
    required this.gas,
    required this.onChanged,
    required this.width,
    required this.height,
  });

  final String label;
  final Color accent;
  final bool gas;
  final void Function(bool pressed) onChanged;
  final double width;
  final double height;

  @override
  State<_Pedal> createState() => _PedalState();
}

class _PedalState extends State<_Pedal> {
  bool _pressed = false;

  void _set(bool p) {
    if (_pressed == p) return;
    setState(() => _pressed = p);
    widget.onChanged(p);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: CustomPaint(
          painter: _PedalPainter(
            pressed: _pressed,
            gas: widget.gas,
            accent: widget.accent,
            label: widget.label,
          ),
        ),
      ),
    );
  }
}

class _PedalPainter extends CustomPainter {
  _PedalPainter({
    required this.pressed,
    required this.gas,
    required this.accent,
    required this.label,
  });

  final bool pressed;
  final bool gas;
  final Color accent;
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    // Zemin gölge
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(4, h * 0.12, w - 4, h - 6), const Radius.circular(16)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Metal montaj plakası
    final mount = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h), const Radius.circular(16));
    canvas.drawRRect(
      mount,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF39404A), Color(0xFF20252C), Color(0xFF161A1F)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawRRect(
        mount,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.10));

    // Kauçuk ped (basınca aşağı çöker + koyulaşır)
    final pad = 6.0;
    final depress = pressed ? 4.0 : 0.0;
    final padRect = Rect.fromLTWH(pad, pad + depress, w - pad * 2, h - pad * 2 - depress);
    final padRR = RRect.fromRectAndRadius(padRect, const Radius.circular(11));
    canvas.drawRRect(
      padRR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pressed
              ? const [Color(0xFF0C0E10), Color(0xFF141619)]
              : const [Color(0xFF242A30), Color(0xFF111417)],
        ).createShader(padRect),
    );

    // Grip ribleri — gaz: dikey; fren: çapraz kafes
    canvas.save();
    canvas.clipRRect(padRR);
    final rib = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = 1.6;
    final hi = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.6;
    if (gas) {
      for (var x = padRect.left + 4; x < padRect.right; x += 5) {
        canvas.drawLine(Offset(x, padRect.top + 3), Offset(x, padRect.bottom - 3), rib);
        canvas.drawLine(Offset(x + 1.4, padRect.top + 3), Offset(x + 1.4, padRect.bottom - 3), hi);
      }
    } else {
      for (var y = padRect.top + 4; y < padRect.bottom; y += 6) {
        canvas.drawLine(Offset(padRect.left + 3, y), Offset(padRect.right - 3, y), rib);
      }
      for (var x = padRect.left + 4; x < padRect.right; x += 6) {
        canvas.drawLine(Offset(x, padRect.top + 3), Offset(x, padRect.bottom - 3), rib);
      }
    }
    canvas.restore();

    // Renk aksanı: pedin alt kenarında ince şerit (+ basınca hâle)
    final stripe = Rect.fromLTWH(
        padRect.left + 6, padRect.bottom - 5, padRect.width - 12, 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(stripe, const Radius.circular(2)),
      Paint()
        ..color = accent.withValues(alpha: pressed ? 1.0 : 0.75)
        ..maskFilter = pressed
            ? const MaskFilter.blur(BlurStyle.normal, 3)
            : null,
    );

    // Etiket (kabartma)
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
          shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: padRect.width);
    tp.paint(canvas,
        Offset(padRect.center.dx - tp.width / 2, padRect.center.dy - tp.height / 2));

    // Basınca üstte accent kenar parıltısı
    if (pressed) {
      canvas.drawRRect(
        mount,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = accent.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_PedalPainter old) =>
      old.pressed != pressed || old.accent != accent || old.gas != gas;
}

// ===========================================================================
//  KARTLAR / MENÜLER
// ===========================================================================

/// Ortada beliren kart katmanı (başarı/başarısız gibi ValueNotifier'a bağlı).
class _CardLayer extends StatelessWidget {
  const _CardLayer({required this.listenable, required this.builder});
  final ValueListenable<bool> listenable;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ValueListenableBuilder<bool>(
        valueListenable: listenable,
        builder: (_, show, _) => IgnorePointer(
          ignoring: !show,
          child: AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: show
                ? Container(
                    color: Colors.black.withValues(alpha: 0.55),
                    alignment: Alignment.center,
                    child: AnimatedScale(
                      scale: show ? 1 : 0.7,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: builder(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Tam ekran karartma + ortada içerik (duraklat/onay).
class _Overlay extends StatelessWidget {
  const _Overlay({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.62),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _PauseMenu extends StatelessWidget {
  const _PauseMenu({
    required this.game,
    required this.accent,
    required this.onResume,
    required this.onRestart,
    required this.onQuit,
  });

  final ParkingGame game;
  final Color accent;
  final VoidCallback onResume, onRestart, onQuit;

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.pause_circle_filled_rounded, color: accent, size: 26),
              const SizedBox(width: 8),
              const Text(
                'PAUSED',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${game.level.name}  ·  ${game.carType.name}',
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 20),
          _WideButton(
            icon: Icons.play_arrow_rounded,
            label: 'Resume',
            color: accent,
            filled: true,
            onTap: onResume,
          ),
          const SizedBox(height: 10),
          _WideButton(
            icon: Icons.refresh_rounded,
            label: 'Restart',
            onTap: onRestart,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<bool>(
                  valueListenable: game.audio.muted,
                  builder: (_, m, _) => _WideButton(
                    icon: m ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    label: m ? 'Sound: Off' : 'Sound: On',
                    onTap: game.audio.toggleMute,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WideButton(
                  icon: Icons.home_rounded,
                  label: 'Main Menu',
                  onTap: onQuit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfirmCard extends StatelessWidget {
  const _ConfirmCard({
    required this.accent,
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  final Color accent;
  final String title, message, cancelLabel, confirmLabel;
  final VoidCallback onCancel, onConfirm;

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.help_outline_rounded, color: Colors.white70, size: 40),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _WideButton(
                  icon: Icons.arrow_back_rounded,
                  label: cancelLabel,
                  color: accent,
                  filled: true,
                  onTap: onCancel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WideButton(
                  icon: Icons.logout_rounded,
                  label: confirmLabel,
                  danger: true,
                  onTap: onConfirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FailCard extends StatelessWidget {
  const _FailCard({required this.game, required this.accent});
  final ParkingGame game;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.dangerous_rounded, color: Color(0xFFFF5470), size: 52),
          const SizedBox(height: 6),
          const Text(
            'WRECKED!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Your car is wrecked. Try again.',
            style: TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _WideButton(
                  icon: Icons.home_rounded,
                  label: 'Menu',
                  onTap: () => game.onRequestMenu?.call(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WideButton(
                  icon: Icons.refresh_rounded,
                  label: 'Retry',
                  color: accent,
                  filled: true,
                  onTap: game.resetLevel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.game, required this.accent});
  final ParkingGame game;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final stars = game.earnedStars.value;
    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${game.level.name}  ·  ${game.carType.name}',
            style: const TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 2),
          const Text(
            'PARKED!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: i < stars ? 1 : 0.001),
                  duration: Duration(milliseconds: 350 + i * 200),
                  curve: Curves.elasticOut,
                  builder: (_, t, _) => Transform.scale(
                    scale: i < stars ? t : 1,
                    child: Icon(
                      i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: i < stars ? const Color(0xFFFFC107) : Colors.white24,
                      size: 46,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Time: ${game.elapsed.value.toStringAsFixed(1)}s   ·   Damage: ${game.damage.value}',
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            '★★★ = no damage · under ${game.level.parTime.toStringAsFixed(0)}s',
            style: const TextStyle(color: Color(0xFFFFC107), fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
          if (game.coinsCollected.value > 0) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.monetization_on_rounded,
                    color: Color(0xFFFFD23F), size: 18),
                const SizedBox(width: 6),
                Text(
                  '+${game.coinsCollected.value}',
                  style: const TextStyle(
                    color: Color(0xFFFFD23F),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _WideButton(
                  icon: Icons.home_rounded,
                  label: 'Menu',
                  onTap: () => game.onRequestMenu?.call(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WideButton(
                  icon: Icons.refresh_rounded,
                  label: 'Retry',
                  onTap: game.resetLevel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WideButton(
                  icon: game.hasNext ? Icons.arrow_forward_rounded : Icons.done_all_rounded,
                  label: game.hasNext ? 'Next' : 'Finish',
                  color: accent,
                  filled: true,
                  onTap: () => game.hasNext
                      ? game.onRequestNext?.call()
                      : game.onRequestMenu?.call(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  ORTAK PARÇALAR
// ===========================================================================

class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        decoration: BoxDecoration(
          color: const Color(0xF21A1E24),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white12),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 30)],
        ),
        child: child,
      ),
    );
  }
}

class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.filled = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool filled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final base = danger ? const Color(0xFFE74C3C) : (color ?? const Color(0xFF4FC3F7));
    final bg = filled ? base : const Color(0xFF262B33);
    final fg = filled ? _readable(base) : Colors.white;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: filled ? null : Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 19),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _readable(Color bg) =>
      bg.computeLuminance() > 0.55 ? Colors.black87 : Colors.white;
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap, this.active = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0xFF2E7DDA) : const Color(0xE014171C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.white10),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

// ===========================================================================
//  DEBUG — sürüş hissi ayar paneli (yalnız geliştirmede görünür)
// ===========================================================================

class _TuningPanel extends StatefulWidget {
  const _TuningPanel({required this.game});
  final ParkingGame game;

  @override
  State<_TuningPanel> createState() => _TuningPanelState();
}

class _TuningPanelState extends State<_TuningPanel> {
  @override
  Widget build(BuildContext context) {
    final t = widget.game.tuning;
    final rows = <(String, double, double, double, void Function(double))>[
      ('Direksiyon açısı', 0.3, 1.0, t.maxSteerAngle, (v) => t.maxSteerAngle = v),
      ('Direksiyon hızı', 1, 8, t.steerSpeed, (v) => t.steerSpeed = v),
      ('Merkeze dönüş', 2, 14, t.steerReturnSpeed, (v) => t.steerReturnSpeed = v),
      ('Hızda kısılma', 0, 0.15, t.steerSpeedSensitivity, (v) => t.steerSpeedSensitivity = v),
      ('Tutunma', 0.4, 4, t.tireGrip, (v) => t.tireGrip = v),
      ('Motor gücü', 20, 160, t.driveForce, (v) => t.driveForce = v),
      ('Fren gücü', 40, 260, t.brakeForce, (v) => t.brakeForce = v),
      ('Motor freni', 2, 30, t.engineBrakeCoef, (v) => t.engineBrakeCoef = v),
      ('Maks hız', 4, 14, t.maxForwardSpeed, (v) => t.maxForwardSpeed = v),
      ('Geri hız', 2, 7, t.maxReverseSpeed, (v) => t.maxReverseSpeed = v),
      ('Zoom', 8, 26, t.baseZoom, (v) => t.baseZoom = v),
      ('Hızda uzaklaşma', 0, 0.6, t.zoomOutPerSpeed, (v) => t.zoomOutPerSpeed = v),
      ('Azami uzaklaşma', 0, 5, t.maxZoomOut, (v) => t.maxZoomOut = v),
      ('İleri bakış', 0, 0.8, t.cameraLookAhead, (v) => t.cameraLookAhead = v),
      ('Kamera takip', 2, 12, t.cameraFollowSpeed, (v) => t.cameraFollowSpeed = v),
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xE014171C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: SizedBox(
        width: 280,
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('DRIVE FEEL (DEBUG)',
                  style: TextStyle(
                      color: Colors.amber,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1)),
            ),
            for (final (label, minV, maxV, value, setter) in rows)
              Row(
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(label,
                        style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                      ),
                      child: Slider(
                        value: value.clamp(minV, maxV),
                        min: minV,
                        max: maxV,
                        onChanged: (v) => setState(() => setter(v)),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 38,
                    child: Text(value.toStringAsFixed(value < 1 ? 2 : 1),
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
