import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:car_parking/game/level.dart';

/// Bölüm haritalarını şematik PNG'ye çizer (build/level_previews/).
/// Amaç: harita tasarımını GÖREREK denetlemek — oyunu açmadan.
Future<void> renderLevel(int index, String outPath) async {
  final lv = levelAt(index);
  const ppm = 14.0; // piksel / metre
  final wpx = ((lv.arena.x + 4) * ppm).ceilToDouble();
  final hpx = ((lv.arena.y + 4) * ppm).ceilToDouble();

  final rec = ui.PictureRecorder();
  final c = Canvas(rec);

  // Zemin
  c.drawRect(Rect.fromLTWH(0, 0, wpx, hpx), Paint()..color = const Color(0xFF23262B));
  c.translate(wpx / 2, hpx / 2);
  c.scale(ppm, ppm);

  final hw = lv.arena.x / 2, hh = lv.arena.y / 2;

  // Arena asfaltı + kata özel atmosfer washi
  c.drawRect(Rect.fromLTRB(-hw, -hh, hw, hh), Paint()..color = const Color(0xFF3A3E44));
  if (lv.theme.ambient.a > 0) {
    c.drawRect(Rect.fromLTRB(-hw, -hh, hw, hh), Paint()..color = lv.theme.ambient);
  }

  // Şehir: yol + kaldırım + zebra
  final city = lv.city;
  if (city != null) {
    final rc = city.roadCenter, rs = city.roadSize;
    // Kaldırımlar
    c.drawRect(
        Rect.fromLTRB(rc.x - rs.x / 2, rc.y - rs.y / 2 - 4, rc.x + rs.x / 2, rc.y - rs.y / 2),
        Paint()..color = const Color(0xFF6B7178));
    c.drawRect(
        Rect.fromLTRB(rc.x - rs.x / 2, rc.y + rs.y / 2, rc.x + rs.x / 2, rc.y + rs.y / 2 + 4),
        Paint()..color = const Color(0xFF6B7178));
    // Yol
    c.drawRect(
        Rect.fromCenter(center: Offset(rc.x, rc.y), width: rs.x, height: rs.y),
        Paint()..color = const Color(0xFF31353B));
    // Orta çizgi
    final lane = Paint()
      ..color = const Color(0xFFF3C43A)
      ..strokeWidth = 0.15;
    for (var x = rc.x - rs.x / 2 + 1; x < rc.x + rs.x / 2; x += 2.2) {
      c.drawLine(Offset(x, rc.y), Offset(x + 1.2, rc.y), lane);
    }
    // Zebra (yalnız yaya geçidi varsa)
    if (city.hasCrosswalk) {
      final zebra = Paint()..color = const Color(0xE6FFFFFF);
      for (var y = rc.y - rs.y / 2 + 0.3; y < rc.y + rs.y / 2 - 0.2; y += 0.9) {
        c.drawRect(Rect.fromLTWH(city.crosswalkX - 0.7, y, 1.4, 0.5), zebra);
      }
    }
    // Binalar
    for (final b in city.buildings) {
      c.drawRect(
          Rect.fromCenter(
              center: Offset(b.center.x, b.center.y), width: b.size.x, height: b.size.y),
          Paint()..color = b.color);
    }
    // Işık (yalnız trafik ışığı varsa)
    if (city.hasSignal) {
      c.drawCircle(Offset(city.lightPos.x, city.lightPos.y), 0.5,
          Paint()..color = const Color(0xFFFFC107));
    }
    // Trafik aracı yolu
    for (final tc in city.cars) {
      c.drawLine(Offset(tc.from.x, tc.from.y), Offset(tc.to.x, tc.to.y),
          Paint()
            ..color = const Color(0x66E91E63)
            ..strokeWidth = 0.3);
    }
    // Yaya yolu
    for (final p in city.peds) {
      c.drawLine(Offset(p.a.x, p.a.y), Offset(p.b.x, p.b.y),
          Paint()
            ..color = const Color(0xAA3949AB)
            ..strokeWidth = 0.25);
    }
  }

  // Boş işaretli park yerleri (park çizgileri)
  for (final b in lv.bays) {
    c.save();
    c.translate(b.center.x, b.center.y);
    c.rotate(b.angle);
    final r = Rect.fromCenter(center: Offset.zero, width: b.width, height: b.depth);
    c.drawRect(r, Paint()..color = const Color(0x0FFFFFFF));
    c.drawRect(
        r,
        Paint()
          ..color = const Color(0x55FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.1);
    c.restore();
  }

  // Duvarlar
  for (final wd in lv.walls) {
    c.drawRect(
        Rect.fromCenter(
            center: Offset(wd.center.x, wd.center.y), width: wd.size.x, height: wd.size.y),
        Paint()..color = const Color(0xFFC9A227));
  }

  void drawCarRect(double x, double y, double angle, Color color,
      {double w = 1.8, double l = 4.0}) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: l),
            const Radius.circular(0.3)),
        Paint()..color = color);
    // Burun (ileri = yerel -y)
    c.drawCircle(const Offset(0, -1.4), 0.35, Paint()..color = const Color(0x66000000));
    c.restore();
  }

  // Park araçları (o katın araç boyutunda)
  for (final pc in lv.parkedCars) {
    drawCarRect(pc.position.x, pc.position.y, pc.angle, pc.color,
        w: lv.aiCarSize.x, l: lv.aiCarSize.y);
  }

  // Hareketli araç yolları
  for (final m in lv.movingCars) {
    for (var i = 0; i + 1 < m.path.length; i++) {
      c.drawLine(Offset(m.path[i].x, m.path[i].y), Offset(m.path[i + 1].x, m.path[i + 1].y),
          Paint()..color = const Color(0xAAE91E63)..strokeWidth = 0.35);
    }
  }

  // Bariyerler
  for (final b in lv.barriers) {
    c.drawLine(Offset(b.from.x, b.from.y), Offset(b.to.x, b.to.y),
        Paint()..color = const Color(0xAAD32F2F)..strokeWidth = 0.5);
  }

  // Dubalar
  for (final cn in lv.cones) {
    c.drawCircle(Offset(cn.position.x, cn.position.y), 0.35,
        Paint()..color = const Color(0xFFFF6D00));
  }

  // Hedef spot
  c.save();
  c.translate(lv.spot.center.x, lv.spot.center.y);
  c.rotate(lv.spot.angle);
  c.drawRect(
      Rect.fromCenter(center: Offset.zero, width: lv.spot.width, height: lv.spot.depth),
      Paint()..color = const Color(0x5543A047));
  c.drawRect(
      Rect.fromCenter(center: Offset.zero, width: lv.spot.width, height: lv.spot.depth),
      Paint()
        ..color = const Color(0xFF4CAF50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15);
  c.restore();

  // Oyuncu başlangıcı — imza mavisi (diğer araçlardan ayrı)
  drawCarRect(lv.carStart.x, lv.carStart.y, lv.carStartAngle, const Color(0xFF2F7BFF),
      w: lv.aiCarSize.x, l: lv.aiCarSize.y);

  // Kar taneleri (Kat 5) en üstte
  if (lv.theme.snow) {
    final rng = Random(7);
    final flake = Paint()..color = const Color(0xCCFFFFFF);
    for (var i = 0; i < (lv.arena.x * lv.arena.y * 0.03).round(); i++) {
      c.drawCircle(
          Offset(rng.nextDouble() * lv.arena.x - hw, rng.nextDouble() * lv.arena.y - hh),
          rng.nextDouble() * 0.12 + 0.06,
          flake);
    }
  }

  final pic = rec.endRecording();
  final img = await pic.toImage(wpx.toInt(), hpx.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(outPath)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bölüm önizlemeleri üret', () async {
    const picks = [29, 40, 55, 66, 96];
    for (final i in picks) {
      await renderLevel(i, 'build/level_previews/level_${i + 1}.png');
    }
  });
}
