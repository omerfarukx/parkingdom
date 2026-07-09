import 'package:shared_preferences/shared_preferences.dart';

import 'car_types.dart';
import 'level.dart';

/// Level ilerlemesini cihazda kalıcı tutar: her level için kazanılan en iyi
/// yıldız sayısı. Level N açık sayılır if N-1 en az 1 yıldızla geçilmişse
/// (0. level her zaman açık).
class Progress {
  Progress._(this._prefs, this._stars, this._coins, this._tierFlags);

  final SharedPreferences _prefs;
  final List<int> _stars; // level başına en iyi yıldız (0 = geçilmedi)
  int _coins; // toplam biriktirilen coin
  int _tierFlags; // coin ile açılan katlar (bit maskesi)

  static const _keyPrefix = 'level_stars_';
  static const _coinKey = 'total_coins';
  static const _tierKey = 'unlocked_tiers';
  static const _coinEarnedPrefix = 'coin_earned_';
  static const _bestPrefix = 'best_time_';

  /// Bir katı coin ile açma bedeli (kat 1'den itibaren artar).
  static int tierCost(int tier) => 40 + (tier - 1) * 30; // Kat2=40, Kat5=130

  static Future<Progress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stars = [
      for (var i = 0; i < levelCount; i++) prefs.getInt('$_keyPrefix$i') ?? 0
    ];
    return Progress._(prefs, stars, prefs.getInt(_coinKey) ?? 0,
        prefs.getInt(_tierKey) ?? 0);
  }

  int get coins => _coins;

  bool get muted => _prefs.getBool('muted') ?? false;
  Future<void> setMuted(bool m) => _prefs.setBool('muted', m);

  bool get haptics => _prefs.getBool('haptics') ?? true;
  Future<void> setHaptics(bool h) => _prefs.setBool('haptics', h);

  /// Bölümün en iyi (en kısa) süresi; yoksa null.
  double? bestTime(int index) => _prefs.getDouble('$_bestPrefix$index');

  /// Süreyi kaydet (yalnız daha iyiyse).
  Future<void> recordTime(int index, double time) async {
    final prev = bestTime(index);
    if (prev == null || time < prev) {
      await _prefs.setDouble('$_bestPrefix$index', time);
    }
  }

  /// Tüm ilerlemeyi sıfırla (yıldız/coin/kat/süre); ayarlar (ses/titreşim) kalır.
  Future<void> resetProgress() async {
    for (var i = 0; i < levelCount; i++) {
      await _prefs.remove('$_keyPrefix$i');
      await _prefs.remove('$_coinEarnedPrefix$i');
      await _prefs.remove('$_bestPrefix$i');
      _stars[i] = 0;
    }
    _coins = 0;
    _tierFlags = 0;
    await _prefs.remove(_coinKey);
    await _prefs.remove(_tierKey);
  }

  /// Bölümün coin'ini SADECE ilk tamamlanışında hesaba geçir (farming önleme).
  Future<void> bankCoins(int index, int n) async {
    if (n <= 0) return;
    if (_prefs.getBool('$_coinEarnedPrefix$index') ?? false) return;
    await _prefs.setBool('$_coinEarnedPrefix$index', true);
    _coins += n;
    await _prefs.setInt(_coinKey, _coins);
  }

  /// Kat coin ile açıldı mı?
  bool tierBought(int tier) => (_tierFlags & (1 << tier)) != 0;

  /// Coin yeterse katı aç (ilk bölümü oynanır olur). Başarılıysa true.
  Future<bool> buyTier(int tier) async {
    final cost = tierCost(tier);
    if (_coins < cost || tierBought(tier)) return false;
    _coins -= cost;
    _tierFlags |= (1 << tier);
    await _prefs.setInt(_coinKey, _coins);
    await _prefs.setInt(_tierKey, _tierFlags);
    return true;
  }

  int starsFor(int index) => _stars[index];

  /// Level N açık: 0. her zaman; bir önceki ≥1 yıldızla geçilmişse; ya da bu
  /// levelin katı coin ile satın alınmışsa (kat başı ilk bölüm).
  bool isUnlocked(int index) =>
      index == 0 ||
      _stars[index - 1] > 0 ||
      (index % levelsPerCar == 0 && tierBought(index ~/ levelsPerCar));

  bool isCompleted(int index) => _stars[index] > 0;

  int get totalStars => _stars.fold(0, (a, b) => a + b);

  /// Level sonucu kaydeder; sadece daha iyiyse günceller.
  Future<void> record(int index, int stars) async {
    if (stars <= _stars[index]) return;
    _stars[index] = stars;
    await _prefs.setInt('$_keyPrefix$index', stars);
  }
}
