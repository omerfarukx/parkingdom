import 'package:flutter/material.dart';

/// PARKINGDOM marka işareti — launcher icon (tool/gen_icon.py) ile birebir aynı
/// görsel: cilalı 3B araç + park cebi + taç. Menü, splash ve level seçim
/// başlığında kullanılır. Tek kaynak: assets/icon/icon.png.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 46, this.glow = true});

  final double size;
  final bool glow;

  static const brand = Color(0xFF2F7BFF);

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.23;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: glow
            ? [BoxShadow(color: brand.withValues(alpha: 0.5), blurRadius: size * 0.4)]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/icon/icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
