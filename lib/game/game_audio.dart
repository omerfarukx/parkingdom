import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

/// Oyunun tüm ses efektlerini yönetir.
///
/// Motor sesi: TEK gerçek kayıt loop'u, devir `setPlaybackRate` ile sürülür —
/// oyunlardaki standart yaklaşım. Perdenin gerçekten değişmesi için:
/// - Android: `PlayerMode.lowLatency` → SoundPool.setRate (perdeyi değiştirir)
/// - Web: `preservesPitch=false` — audioplayers'ın <audio> elemanları DOM'a
///   eklenmediği için web/index.html'deki prototip yaması hallediyor
///
/// Web'de tarayıcı autoplay engeli yüzünden loop'lar ilk kullanıcı
/// girişinde başlatılır ([ensureStarted]); başarısız olursa sonraki
/// girişte yeniden dener.
class GameAudio {
  static const _allFiles = [
    'engine_loop.wav',
    'skid_loop.wav',
    'crash.wav',
    'success.wav',
  ];

  AudioPlayer? _engine;
  AudioPlayer? _skid;
  double _engineRate = -1;
  double _engineVol = -1;
  double _skidVol = -1;
  double _rpm = 0;
  double _skidSmooth = 0;
  double _volTimer = 0;
  bool _loaded = false;
  bool _started = false;
  bool _starting = false;

  /// Yazma aralığı — rate/hacmi her karede platform kanalına yazmak
  /// web'de basamaklı değişim çıtırtısına (zipper) yol açıyor.
  static const _volInterval = 0.055;

  /// Ses açık/kapalı — HUD'daki hoparlör düğmesi dinler.
  final ValueNotifier<bool> muted = ValueNotifier(false);

  /// Mute değişince kaydetmek için (main → Progress).
  void Function(bool muted)? onMuteChanged;

  bool _suspended = false;

  /// Uygulama arka plana alınınca loop'ları duraklat, öne gelince sürdür.
  Future<void> setSuspended(bool s) async {
    if (_suspended == s) return;
    _suspended = s;
    if (s) {
      await _engine?.pause();
      await _skid?.pause();
    } else if (_started && !muted.value) {
      await _engine?.resume();
      await _skid?.resume();
    }
  }

  void toggleMute() {
    muted.value = !muted.value;
    onMuteChanged?.call(muted.value);
    if (muted.value) {
      // Loop'ları hemen sustur; tek atımlıklar play tarafında engellenir
      _engine?.setVolume(0);
      _engineVol = 0;
      _skid?.setVolume(0);
      _skidVol = 0;
      _skidSmooth = 0;
    }
    // Açılınca hacimler bir sonraki update turunda kendiliğinden toparlanır
  }

  Future<void> preload() async {
    await FlameAudio.audioCache.loadAll(_allFiles);
    _loaded = true;
  }

  /// İlk kullanıcı girişinde çağrılır; loop'ları başlatır.
  void ensureStarted() {
    if (_started || _starting || !_loaded) return;
    _start();
  }

  Future<void> _start() async {
    _starting = true;
    try {
      final engine = AudioPlayer();
      // lowLatency: Android'de SoundPool → setRate gerçek perde değişimi.
      // Kaynak atanmadan ÖNCE ayarlanmalı.
      await engine.setPlayerMode(PlayerMode.lowLatency);
      await engine.setReleaseMode(ReleaseMode.loop);
      await engine.setVolume(0);
      await engine.setSource(AssetSource('audio/engine_loop.wav'));
      await engine.resume();
      _engine = engine;
      _skid = await FlameAudio.loop('skid_loop.wav', volume: 0);
      _started = true;
    } catch (_) {
      // Autoplay engeli (web) — bir sonraki girişte yeniden denenir
      _engine?.dispose();
      _engine = null;
      _skid?.stop();
    }
    _starting = false;
  }

  /// Her karede çağrılır. [speedRatio] 0..1 (hız / azami hız),
  /// [throttle] -1..1, [skidIntensity] 0..1.
  void update(
    double dt, {
    required double speedRatio,
    required double throttle,
    required double skidIntensity,
  }) {
    if (!_started || muted.value || _suspended) return;

    // Hedef devir: hız baskın, gaz anlık katkı verir
    final target = (speedRatio * 0.78 + throttle.abs() * 0.22).clamp(0.0, 1.0);
    // Devir yükselirken hızlı, düşerken yavaş — motor ataleti hissi
    final rate = target > _rpm ? 1.5 : 0.8;
    _rpm += (target - _rpm).clamp(-rate * dt, rate * dt);

    // Gıcırtı zarfı: hızlı bastırır, yavaş bırakır (her kare yumuşatılır)
    final skidTarget = skidIntensity.clamp(0.0, 1.0);
    final skidRate = skidTarget > _skidSmooth ? 6.0 : 3.0;
    _skidSmooth +=
        (skidTarget - _skidSmooth).clamp(-skidRate * dt, skidRate * dt);

    // Platform kanalına seyrek yaz — zipper önleme
    _volTimer += dt;
    if (_volTimer < _volInterval) return;
    _volTimer = 0;

    // Devir → perde: rölanti 0.75×, tam devir 1.9× (SoundPool sınırı 2.0)
    final engineRate = 0.75 + _rpm * 1.15;
    if ((engineRate - _engineRate).abs() > 0.012) {
      _engineRate = engineRate;
      _engine?.setPlaybackRate(engineRate);
    }
    final engineVol = 0.30 + 0.28 * _rpm + throttle.abs() * 0.08;
    if ((engineVol - _engineVol).abs() > 0.02) {
      _engineVol = engineVol;
      _engine?.setVolume(engineVol.clamp(0.0, 1.0));
    }
    if ((_skidSmooth - _skidVol).abs() > 0.02 ||
        (_skidSmooth == 0 && _skidVol > 0)) {
      _skidVol = _skidSmooth;
      _skid?.setVolume(_skidSmooth.clamp(0.0, 1.0));
    }
  }

  /// Çarpışma sesi — şiddet çarpma hızıyla ölçeklenir.
  void playCrash(double impactSpeed) {
    if (!_started || muted.value) return;
    final vol = (0.35 + impactSpeed * 0.10).clamp(0.35, 1.0);
    FlameAudio.play('crash.wav', volume: vol);
  }

  /// Park başarı jingle'ı.
  void playSuccess() {
    if (!_started || muted.value) return;
    FlameAudio.play('success.wav', volume: 0.9);
  }

  void dispose() {
    _engine?.dispose();
    _skid?.dispose();
  }
}
