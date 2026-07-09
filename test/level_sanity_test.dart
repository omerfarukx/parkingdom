import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:car_parking/game/level.dart';

/// 150 bölümün her birini üretip geometrik sağlamlığını denetler:
/// - spawn ve hedef arena içinde,
/// - spawn hiçbir park aracının içinde değil,
/// - hedef park yeri boş (üstünde park aracı yok),
/// - koordinatlar sonlu (NaN yok).
/// Oynanış zorluğunu değil, ÇÖZÜLEBİLİRLİĞİN ön koşullarını doğrular.
void main() {
  test('tüm bölümler geometrik olarak sağlam', () {
    final problems = <String>[];

    bool finite(Vector2 v) => v.x.isFinite && v.y.isFinite;

    for (var i = 0; i < levelCount; i++) {
      final lv = levelAt(i);
      final hw = lv.arena.x / 2, hh = lv.arena.y / 2;
      final tag = 'Bölüm ${i + 1}';

      if (!finite(lv.carStart) || !finite(lv.spot.center)) {
        problems.add('$tag: NaN koordinat');
        continue;
      }

      // Spawn arena içinde mi?
      if (lv.carStart.x.abs() > hw - 1.0 || lv.carStart.y.abs() > hh - 1.0) {
        problems.add('$tag: spawn arena dışında ${lv.carStart}');
      }
      // Hedef merkez arena içinde mi?
      if (lv.spot.center.x.abs() > hw || lv.spot.center.y.abs() > hh) {
        problems.add('$tag: hedef arena dışında ${lv.spot.center}');
      }

      // Spawn bir park aracının üstünde mi? (gövde merkez mesafesi)
      for (final pc in lv.parkedCars) {
        final dist = (pc.position - lv.carStart).length;
        if (dist < 2.0) {
          problems.add(
              '$tag: spawn park aracına çok yakın (d=${dist.toStringAsFixed(2)})');
          break;
        }
      }

      // Hedef park yeri boş mu? (üstünde park aracı olmamalı)
      for (final pc in lv.parkedCars) {
        final dist = (pc.position - lv.spot.center).length;
        if (dist < 1.8) {
          problems.add(
              '$tag: hedefin üstünde park aracı (d=${dist.toStringAsFixed(2)})');
          break;
        }
      }

      // Harita okunabilir yapı taşısın: araç + işaretli boş yer toplamı yeterli
      final structures = lv.parkedCars.length + lv.bays.length;
      if (structures < 6) {
        problems.add('$tag: harita çok boş ($structures araç+cep)');
      }

      // Park araçları birbirinin üstünde olmamalı (dolgu/paketleme hatası)
      for (var a = 0; a < lv.parkedCars.length; a++) {
        for (var b = a + 1; b < lv.parkedCars.length; b++) {
          final dist =
              (lv.parkedCars[a].position - lv.parkedCars[b].position).length;
          if (dist < 1.6) {
            problems.add(
                '$tag: iki park aracı çakışıyor (d=${dist.toStringAsFixed(2)})');
            a = lv.parkedCars.length; // dış döngüyü de kır
            break;
          }
        }
      }
    }

    expect(problems, isEmpty,
        reason: 'Sorunlu bölümler:\n${problems.join('\n')}');
  });
}
