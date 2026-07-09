import 'package:flutter_test/flutter_test.dart';
import 'package:car_parking/game/level.dart';
import 'package:car_parking/game/track.dart';
import 'package:car_parking/game/city.dart';

void main() {
  test('Kat 3 şehir bölümü doğru kuruluyor', () {
    // Kat 3 = index 60..89 → şehir ortamı
    for (final i in [60, 72, 89]) {
      final lv = levelAt(i);
      expect(lv.env, LevelEnv.city, reason: 'B${i + 1} city olmalı');
      expect(lv.city, isNotNull);
      expect(lv.city!.cars, isNotEmpty);
      expect(lv.city!.peds, isNotEmpty);
      expect(lv.city!.buildings, isNotEmpty);

      final built = buildLevel(lv);
      expect(built.cityCars.length, lv.city!.cars.length);
      expect(built.pedestrians.length, lv.city!.peds.length);
      expect(built.signal, isNotNull);
      expect(built.components.whereType<RoadDetail>().length, 1);
      expect(built.components.whereType<TrafficLight>().length, 1);
      expect(built.components.whereType<Building>().isNotEmpty, true);
      expect(built.components.whereType<CityCar>().isNotEmpty, true);
      expect(built.components.whereType<Pedestrian>().isNotEmpty, true);
    }
  });

  test('Sadece yoğun şehir bölümlerinde ışık/akan trafik/yaya var', () {
    // Yoğun şehir = lv.city.hasSignal. Bu bölümlerde trafik+yaya olmalı; diğer
    // her bölümde (otopark ya da sakin sokak) trafik/yaya olmamalı.
    for (var i = 0; i < 150; i++) {
      final lv = levelAt(i);
      final built = buildLevel(lv);
      final busy = lv.city?.hasSignal ?? false;
      if (busy) {
        expect(built.cityCars, isNotEmpty, reason: 'B${i + 1} yoğun şehir → trafik');
        expect(built.pedestrians, isNotEmpty, reason: 'B${i + 1} yoğun şehir → yaya');
      } else {
        expect(built.cityCars, isEmpty, reason: 'B${i + 1} akan trafik olmamalı');
        expect(built.pedestrians, isEmpty, reason: 'B${i + 1} yaya olmamalı');
      }
    }
  });
}
