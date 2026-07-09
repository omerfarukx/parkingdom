import 'dart:math' show min;

import 'package:flutter/material.dart';

import '../game/car.dart' show drawCar;
import '../game/car_types.dart';
import '../game/level.dart';
import '../game/progress.dart';
import 'brand.dart';

/// Ayarlar/Nasıl-Oynanır penceresini açar. Menü ve level seçim ekranı paylaşır.
Future<void> showGameSettings(BuildContext context, Progress progress) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (_) => _SettingsDialog(progress: progress),
  );
}

/// Level seçim ekranı — yarış oyunu araç-seçim tarzı. Solda spot ışığı
/// altında araç + performans göstergeleri, sağda o sınıfın bölüm ızgarası.
class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({
    super.key,
    required this.progress,
    required this.onSelect,
    this.onBack,
  });

  final Progress progress;
  final void Function(int levelIndex) onSelect;

  /// Verilirse başlıkta bir geri oku gösterir (ana menüye döner).
  final VoidCallback? onBack;

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> {
  late int _tier;

  Progress get progress => widget.progress;

  static const _bg = Color(0xFF0C0D10);
  static const _panel = Color(0xFF15171C);
  static const _stroke = Color(0xFF23262D);
  static const _muted = Color(0xFF808792);
  static const _yellow = Color(0xFFFFC531);

  int get _continueIndex {
    for (var i = 0; i < levelCount; i++) {
      if (progress.isUnlocked(i) && !progress.isCompleted(i)) return i;
    }
    return levelCount - 1;
  }

  @override
  void initState() {
    super.initState();
    _tier = carTierFor(_continueIndex);
  }

  ({int start, int end}) _range(int tier) {
    final start = tier * levelsPerCar;
    return (start: start, end: min(start + levelsPerCar, levelCount));
  }

  int _playIndex(int tier) {
    final r = _range(tier);
    for (var i = r.start; i < r.end; i++) {
      if (progress.isUnlocked(i) && !progress.isCompleted(i)) return i;
    }
    return r.start;
  }

  Future<void> _buyTier(int tier) async {
    final ok = await progress.buyTier(tier);
    if (ok && mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    await showGameSettings(context, progress);
    if (mounted) setState(() {}); // sıfırlama/ayar sonrası tazele
  }

  @override
  Widget build(BuildContext context) {
    final accent = carTypes[_tier].accent;
    final w = MediaQuery.sizeOf(context).width;
    final showcaseW = (w * 0.4).clamp(230.0, 380.0);
    return Scaffold(
      backgroundColor: _bg,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.1),
            radius: 1.5,
            colors: [accent.withValues(alpha: 0.10), _bg],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _header(),
              _carStrip(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                          width: showcaseW, child: _showcase(_tier, accent)),
                      const SizedBox(width: 14),
                      Expanded(child: _bayGrid(_tier, accent)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(Widget icon, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [icon, const SizedBox(width: 6), ...children],
      ),
    );
  }

  // --- Başlık ---
  Widget _header() {
    final total = progress.totalStars;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.onBack != null) ...[
            Material(
              color: _panel,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
                side: const BorderSide(color: _stroke),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: widget.onBack,
                child: const Padding(
                  padding: EdgeInsets.all(9),
                  child: Icon(Icons.arrow_back_rounded,
                      color: Colors.white70, size: 20),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BrandMark(size: 36),
                  const SizedBox(width: 12),
                  const Flexible(
                    child: Text(
                      'PARKINGDOM',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(left: 15, top: 3),
                child: Text(
                  'RULE EVERY SPOT',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ],
          ),
          ),
          const Spacer(),
          _chip(const Icon(Icons.monetization_on_rounded,
              color: Color(0xFFFFD23F), size: 19), [
            Text('${progress.coins}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(width: 10),
          _chip(const Icon(Icons.star_rounded, color: _yellow, size: 19), [
            Text('$total',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
            Text(' / ${levelCount * 3}',
                style: const TextStyle(color: _muted, fontSize: 12.5)),
          ]),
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
                child: Icon(Icons.settings_rounded, color: Colors.white70, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Araç sınıfı şeridi ---
  Widget _carStrip() {
    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: carTypes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, tier) {
          final ct = carTypes[tier];
          final locked = !progress.isUnlocked(_range(tier).start);
          final selected = tier == _tier;
          final accent = ct.accent;
          return GestureDetector(
            onTap: () => setState(() => _tier = tier),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 78,
              decoration: BoxDecoration(
                color: selected ? accent.withValues(alpha: 0.14) : _panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? accent : _stroke,
                  width: selected ? 2 : 1,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                            color: accent.withValues(alpha: 0.3),
                            blurRadius: 16,
                            spreadRadius: -2)
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Opacity(
                      opacity: locked ? 0.35 : 1,
                      child: CustomPaint(
                          painter: _CarSilhouette(ct), size: Size.infinite),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (locked) ...[
                          const Icon(Icons.lock, color: _muted, size: 10),
                          const SizedBox(width: 3),
                        ],
                        Text(
                          ct.name,
                          style: TextStyle(
                            color: selected ? Colors.white : _muted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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

  // --- Sol: araç showcase + istatistikler + CTA ---
  Widget _showcase(int tier, Color accent) {
    final ct = carTypes[tier];
    final r = _range(tier);
    var stars = 0, done = 0;
    for (var i = r.start; i < r.end; i++) {
      stars += progress.starsFor(i);
      if (progress.isCompleted(i)) done++;
    }
    final maxStars = (r.end - r.start) * 3;
    final unlocked = progress.isUnlocked(r.start);
    final playIndex = _playIndex(tier);

    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _stroke),
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SingleChildScrollView(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('FLOOR ${tier + 1}',
              style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3)),
          Text(ct.name,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  height: 1.05)),
          const SizedBox(height: 12),
          // Araç (spot ışığı) + istatistikler yan yana
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: 0.38),
                      Colors.transparent
                    ],
                  ),
                ),
                child: Opacity(
                  opacity: unlocked ? 1 : 0.4,
                  child: CustomPaint(painter: _CarSilhouette(ct)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (label, value) in _stats(ct))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _StatMeter(
                            label: label, value: value, accent: accent),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: _yellow, size: 15),
              const SizedBox(width: 4),
              Text('$stars/$maxStars',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: done / (r.end - r.start),
                    minHeight: 5,
                    backgroundColor: const Color(0xFF262A31),
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (unlocked)
            _PlayButton(
              accent: accent,
              enabled: true,
              label: done > 0 ? 'CONTINUE' : 'PLAY',
              sub: 'Level ${playIndex + 1}',
              onTap: () => widget.onSelect(playIndex),
            )
          else
            Builder(builder: (_) {
              final cost = Progress.tierCost(tier);
              final canBuy = progress.coins >= cost;
              return _PlayButton(
                accent: const Color(0xFFFFD23F),
                enabled: canBuy,
                overrideIcon:
                    canBuy ? Icons.lock_open_rounded : Icons.lock_rounded,
                label: canBuy ? 'UNLOCK' : 'LOCKED',
                sub: canBuy
                    ? '$cost coins — tap to unlock'
                    : 'Finish previous floor or earn $cost coins',
                onTap: canBuy ? () => _buyTier(tier) : null,
              );
            }),
        ],
        ),
      ),
    );
  }

  /// Araç sınıfının performans göstergeleri (fizik çarpanlarından).
  List<(String, double)> _stats(CarType ct) {
    double norm(double v, double lo, double hi) =>
        ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    return [
      ('SPEED', norm(ct.speedMul, 0.9, 1.32)),
      ('AGILITY', norm(ct.steerMul, 0.8, 1.2)),
      ('GRIP', norm(ct.gripMul, 0.88, 1.2)),
      ('SIZE', norm(ct.length, 3.4, 5.4)),
    ];
  }

  // --- Sağ: bölüm ızgarası ---
  Widget _bayGrid(int tier, Color accent) {
    final r = _range(tier);
    final next = _continueIndex;
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 104,
        mainAxisExtent: 96,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: r.end - r.start,
      itemBuilder: (context, j) {
        final i = r.start + j;
        return _BayTile(
          index: i,
          accent: accent,
          stars: progress.starsFor(i),
          unlocked: progress.isUnlocked(i),
          isNext: i == next,
          bestTime: progress.bestTime(i),
          onTap: () => widget.onSelect(i),
        );
      },
    );
  }
}

/// Tek istatistik göstergesi — 5 blok pip.
class _StatMeter extends StatelessWidget {
  const _StatMeter(
      {required this.label, required this.value, required this.accent});

  final String label;
  final double value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final filled = (value * 5).round().clamp(0, 5);
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label,
              style: const TextStyle(
                  color: Color(0xFF9AA2AD),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1)),
        ),
        for (var i = 0; i < 5; i++)
          Expanded(
            child: Container(
              height: 7,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: i < filled ? accent : const Color(0xFF262A31),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Showcase oyna butonu — accent gradyan + play ikonu.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.accent,
    required this.enabled,
    required this.label,
    required this.sub,
    required this.onTap,
    this.overrideIcon,
  });

  final Color accent;
  final bool enabled;
  final String label;
  final String sub;
  final VoidCallback? onTap;
  final IconData? overrideIcon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: enabled
                ? LinearGradient(colors: [
                    accent,
                    Color.lerp(accent, Colors.black, 0.25)!,
                  ])
                : null,
            color: enabled ? null : const Color(0xFF1E2127),
            border: enabled ? null : Border.all(color: const Color(0xFF2A2E35)),
            boxShadow: enabled
                ? [
                    BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 16,
                        spreadRadius: -3,
                        offset: const Offset(0, 4))
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(overrideIcon ?? (enabled ? Icons.play_arrow_rounded : Icons.lock),
                  color: enabled ? Colors.black87 : const Color(0xFF6B7280),
                  size: 24),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: enabled ? Colors.black87 : const Color(0xFF6B7280),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          height: 1)),
                  Text(sub,
                      style: TextStyle(
                          color: enabled
                              ? Colors.black.withValues(alpha: 0.6)
                              : const Color(0xFF565C66),
                          fontSize: 10.5,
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

/// Bölüm karesi.
class _BayTile extends StatelessWidget {
  const _BayTile({
    required this.index,
    required this.accent,
    required this.stars,
    required this.unlocked,
    required this.isNext,
    required this.onTap,
    this.bestTime,
  });

  final int index;
  final Color accent;
  final int stars;
  final bool unlocked;
  final bool isNext;
  final double? bestTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!unlocked) {
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFF141619),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFF21242B)),
        ),
        child: const Center(
            child: Icon(Icons.lock, color: Color(0xFF3A3F48), size: 20)),
      );
    }
    final done = stars > 0;
    return Material(
      color: done ? accent.withValues(alpha: 0.14) : const Color(0xFF181B21),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
                color: isNext
                    ? accent
                    : (stars == 3 ? accent.withValues(alpha: 0.6) : const Color(0xFF262A31)),
                width: isNext ? 2.2 : 1.2),
            boxShadow: isNext
                ? [
                    BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 14,
                        spreadRadius: 0)
                  ]
                : null,
          ),
          child: Stack(
            children: [
              // Park cebi şeritleri (imza motifi)
              Positioned.fill(
                child: CustomPaint(
                  painter: _BayLines(
                      done ? accent.withValues(alpha: 0.5) : const Color(0x22FFFFFF)),
                ),
              ),
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${index + 1}',
                        style: TextStyle(
                            color: done ? Colors.white : Colors.white70,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var s = 0; s < 3; s++)
                          Icon(
                              s < stars
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: s < stars
                                  ? const Color(0xFFFFC531)
                                  : const Color(0xFF3A3F48),
                              size: 13),
                      ],
                    ),
                    if (bestTime != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('${bestTime!.toStringAsFixed(1)}s',
                            style: const TextStyle(
                                color: Color(0xFF8A929E),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
              if (isNext)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(11),
                          topRight: Radius.circular(11)),
                    ),
                    child: const Text('NEXT',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.black,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ayarlar + Nasıl Oynanır penceresi.
class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.progress});
  final Progress progress;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late bool _sound = !widget.progress.muted;
  late bool _haptics = widget.progress.haptics;
  bool _confirmReset = false;

  static const _accent = Color(0xFF2F7BFF);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
          decoration: BoxDecoration(
            color: const Color(0xFF15181E),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white12),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('SETTINGS',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5)),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    ),
                  ],
                ),
                _toggle(Icons.volume_up_rounded, 'Sound', _sound, (v) {
                  setState(() => _sound = v);
                  widget.progress.setMuted(!v);
                }),
                _toggle(Icons.vibration_rounded, 'Vibration', _haptics, (v) {
                  setState(() => _haptics = v);
                  widget.progress.setHaptics(v);
                }),
                const SizedBox(height: 14),
                _divider(),
                const SizedBox(height: 12),
                const Text('HOW TO PLAY',
                    style: TextStyle(
                        color: _accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2)),
                const SizedBox(height: 10),
                _tip('🎡', 'Drag the steering wheel to turn.'),
                _tip('⛽', 'Hold GAS to drive, BRAKE to stop.'),
                _tip('⚙️', 'Gear: P holds · R reverse · N neutral · D drive.'),
                _tip('🎯', 'Reach the glowing spot, straighten, and stop.'),
                _tip('🪙', 'Drive over coins to collect them.'),
                _tip('❤️', 'Crashes hurt — a few wreck your car.'),
                _tip('🚶', 'Never hit pedestrians in the city.'),
                _tip('⭐', '3 stars: no damage and under par time.'),
                const SizedBox(height: 14),
                _divider(),
                const SizedBox(height: 12),
                if (!_confirmReset)
                  _resetButton(
                    'Reset Progress',
                    const Color(0xFF2A2E35),
                    () => setState(() => _confirmReset = true),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: _resetButton('Cancel', const Color(0xFF2A2E35),
                            () => setState(() => _confirmReset = false)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _resetButton('Erase All', const Color(0xFFE0453C),
                            () async {
                          await widget.progress.resetProgress();
                          if (context.mounted) Navigator.of(context).pop();
                        }),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() => Container(height: 1, color: Colors.white10);

  Widget _toggle(
      IconData icon, String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          const Spacer(),
          Switch(
            value: value,
            activeThumbColor: _accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _tip(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 13.5, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _resetButton(String label, Color color, VoidCallback onTap) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

/// Park cebi şeritleri — bölüm karesini park yeri gibi gösterir (imza).
class _BayLines extends CustomPainter {
  _BayLines(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const inset = 11.0;
    final top = size.height * 0.16;
    final bot = size.height - 8;
    // Sol/sağ cep çizgileri
    canvas.drawLine(Offset(inset, top), Offset(inset, bot), p);
    canvas.drawLine(Offset(size.width - inset, top), Offset(size.width - inset, bot), p);
    // Üst kapak (cep dibi)
    canvas.drawLine(Offset(inset, top), Offset(size.width - inset, top), p);
  }

  @override
  bool shouldRepaint(_BayLines old) => old.color != color;
}

/// Araç sınıfının üstten silueti — oyunun kendi çizimini kullanır.
class _CarSilhouette extends CustomPainter {
  _CarSilhouette(this.type);
  final CarType type;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final s = min(size.width / (type.width + 1.0),
        size.height / (type.length + 1.0));
    canvas.scale(s);
    drawCar(
      canvas,
      color: type.color,
      width: type.width,
      length: type.length,
      style: type.style,
      spriteKey: type.sprite,
    );
  }

  @override
  bool shouldRepaint(_CarSilhouette oldDelegate) => oldDelegate.type != type;
}
