// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:car_parking/game/level.dart';

void main() {
  test('zorluk denetimi — en kolay bölümler', () {
    final rows = <(int, double, String)>[];
    for (var i = 0; i < 150; i++) {
      final lv = levelAt(i);
      final carW = lv.aiCarSize.x, carL = lv.aiCarSize.y;
      final sideMargin = (lv.spot.width - carW) / 2;
      final endMargin = (lv.spot.depth - carL) / 2;
      final obstacles = lv.cones.length +
          lv.movingCars.length * 3 +
          lv.barriers.length * 3 +
          lv.walls.length; // duvar/kolon
      // Kolaylık skoru: gevşek spot + az engel = kolay (yüksek skor)
      final looseness = (sideMargin + endMargin);
      final easy = looseness * 2.0 - obstacles * 0.5;
      final kat = (i ~/ 30) + 1;
      rows.add((
        i,
        easy,
        'B${i + 1}(K$kat) yan=${sideMargin.toStringAsFixed(2)} '
            'uc=${endMargin.toStringAsFixed(2)} engel=$obstacles '
            'duba=${lv.cones.length} traf=${lv.movingCars.length} '
            'bar=${lv.barriers.length} kol=${lv.walls.length} par=${lv.parTime.toStringAsFixed(0)}'
      ));
    }
    rows.sort((a, b) => b.$2.compareTo(a.$2));
    print('=== EN KOLAY 24 BÖLÜM (öğretici hariç) ===');
    var shown = 0;
    for (final r in rows) {
      if (r.$1 < 3) continue; // öğretici atla
      print('skor ${r.$2.toStringAsFixed(1)} :: ${r.$3}');
      if (++shown >= 24) break;
    }
  });
}
