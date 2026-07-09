import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/parking_game.dart';
import 'game/progress.dart';
import 'ui/hud.dart';
import 'ui/level_select.dart';
import 'ui/main_menu.dart';
import 'ui/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sürüş oyunu — direksiyon+pedallar için yatay mod, tam ekran (Android)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // Kenney sprite'larını önceden yükle (araba/duba/asfalt)
  try {
    await Flame.images.loadAll([
      'car_hatch.png',
      'car_sedan.png',
      'car_suv.png',
      'car_sport.png',
      'car_truck.png',
      'ai_taxi.png',
      'ai_police.png',
      'ai_minitruck.png',
      'cone.png',
      'asphalt.jpg',
    ]);
  } catch (_) {
    // Yüklenmezse vektör yedek çizime düşer
  }
  runApp(const CarParkingApp());
}

class CarParkingApp extends StatelessWidget {
  const CarParkingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parkingdom',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const RootScreen(),
    );
  }
}

/// Menü ↔ oyun geçişini ve ilerleme durumunu yöneten kök ekran.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  Progress? _progress;
  int? _playing; // oynanan level; null = menü
  bool _showLevels = false; // ana menü ↔ bölüm seçim
  bool _splashDone = false; // açılış animasyonu bitti mi

  @override
  void initState() {
    super.initState();
    Progress.load().then((p) => setState(() => _progress = p));
  }

  Future<void> _onComplete(
      int levelIndex, int stars, int coins, double timeSec) async {
    await _progress!.record(levelIndex, stars);
    await _progress!.bankCoins(levelIndex, coins); // yalnız ilk geçişte
    await _progress!.recordTime(levelIndex, timeSec); // en iyi süre
    if (mounted) setState(() {}); // menü güncellensin
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: KeyedSubtree(key: ValueKey(_screenKey), child: _screen()),
    );
  }

  /// Geçerli ekranı ayırt eden anahtar (AnimatedSwitcher çapraz-geçişi için).
  String get _screenKey {
    if (!_splashDone || _progress == null) return 'splash';
    if (_playing != null) return 'game-$_playing';
    return _showLevels ? 'levels' : 'menu';
  }

  Widget _screen() {
    // Açılış animasyonu + ilerleme yüklemesi bitene kadar splash göster
    if (!_splashDone || _progress == null) {
      return SplashScreen(onFinish: () => setState(() => _splashDone = true));
    }
    final progress = _progress!;
    if (_playing == null) {
      if (_showLevels) {
        return LevelSelectScreen(
          progress: progress,
          onSelect: (i) => setState(() => _playing = i),
          onBack: () => setState(() => _showLevels = false),
        );
      }
      return MainMenuScreen(
        progress: progress,
        onPlay: (i) => setState(() => _playing = i),
        onLevels: () => setState(() => _showLevels = true),
      );
    }
    return GamePage(
      levelIndex: _playing!,
      progress: progress,
      onMenu: () => setState(() => _playing = null),
      onComplete: _onComplete,
    );
  }
}

/// Bir leveli oynatan sayfa. "Sonraki" seçilince oyunu yeni level ile
/// yeniden kurar (ValueKey ile GameWidget yeniden yaratılır).
class GamePage extends StatefulWidget {
  const GamePage({
    super.key,
    required this.levelIndex,
    required this.progress,
    required this.onMenu,
    required this.onComplete,
  });

  final int levelIndex;
  final Progress progress;
  final VoidCallback onMenu;
  final Future<void> Function(int levelIndex, int stars, int coins, double timeSec)
      onComplete;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late ParkingGame _game;

  @override
  void initState() {
    super.initState();
    _build(widget.levelIndex);
  }

  void _build(int index) {
    _game = ParkingGame(levelIndex: index)
      ..onRequestMenu = widget.onMenu
      ..onRequestNext = _next
      ..onComplete = ((stars, coins, t) =>
          widget.onComplete(index, stars, coins, t))
      ..hapticsEnabled = widget.progress.haptics
      ..audio.muted.value = widget.progress.muted
      ..audio.onMuteChanged = widget.progress.setMuted;
  }

  void _next() {
    if (_game.hasNext) {
      setState(() => _build(_game.levelIndex + 1));
    } else {
      widget.onMenu();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<ParkingGame>(
        key: ValueKey(_game),
        game: _game,
        overlayBuilderMap: {
          'hud': (context, game) => Hud(game: game),
        },
        initialActiveOverlays: const ['hud'],
      ),
    );
  }
}
