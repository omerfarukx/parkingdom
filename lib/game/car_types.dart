import 'dart:ui';

/// Araç gövde stili — [drawCar] küçük ayırt edici detayları buna göre çizer.
enum CarStyle { hatchback, sedan, suv, sport, truck }

/// Bir araç sınıfı: boyut, renk, sürüş hissi çarpanları ve UI accent'i.
/// Her 30 bölümde bir sonraki tipe geçilir ([carTypeFor]).
class CarType {
  const CarType({
    required this.name,
    required this.style,
    required this.color,
    required this.accent,
    required this.sprite,
    required this.width,
    required this.length,
    required this.wheelbase,
    required this.trackWidth,
    required this.gripMul,
    required this.steerMul,
    required this.driveMul,
    required this.speedMul,
  });

  final String name;
  final CarStyle style;
  final Color color; // gövde rengi (sprite yoksa yedek çizim)
  final Color accent; // UI tier rengi (otopark bölge kodu)
  final String sprite; // Kenney araba sprite anahtarı (assets/images/)
  final double width;
  final double length;
  final double wheelbase;
  final double trackWidth;

  // CarTuning taban değerlerine uygulanan çarpanlar
  final double gripMul;
  final double steerMul;
  final double driveMul;
  final double speedMul;
}

/// 5 sınıf, artan zorlukta: çevik hatchback → hantal kamyonet.
const carTypes = <CarType>[
  CarType(
    name: 'Hatchback',
    style: CarStyle.hatchback,
    color: Color(0xFF26A69A),
    accent: Color(0xFF35C6C0),
    sprite: 'car_hatch.png',
    width: 1.65,
    length: 3.5,
    wheelbase: 2.25,
    trackWidth: 1.42,
    gripMul: 1.12,
    steerMul: 1.12,
    driveMul: 1.02,
    speedMul: 0.98,
  ),
  CarType(
    name: 'Sedan',
    style: CarStyle.sedan,
    color: Color(0xFFE53935),
    accent: Color(0xFF4F9CF7),
    sprite: 'car_sedan.png',
    width: 1.8,
    length: 4.0,
    wheelbase: 2.6,
    trackWidth: 1.5,
    gripMul: 1.0,
    steerMul: 1.0,
    driveMul: 1.0,
    speedMul: 1.0,
  ),
  CarType(
    name: 'SUV',
    style: CarStyle.suv,
    color: Color(0xFF43A047),
    accent: Color(0xFF57B368),
    sprite: 'car_suv.png',
    width: 1.95,
    length: 4.5,
    wheelbase: 2.8,
    trackWidth: 1.6,
    gripMul: 1.0,
    steerMul: 0.9,
    driveMul: 1.06,
    speedMul: 1.0,
  ),
  CarType(
    name: 'Sport',
    style: CarStyle.sport,
    color: Color(0xFFFFB300),
    accent: Color(0xFFFF8A3D),
    sprite: 'car_sport.png',
    width: 1.85,
    length: 4.25,
    wheelbase: 2.55,
    trackWidth: 1.56,
    gripMul: 1.18,
    steerMul: 1.06,
    driveMul: 1.28,
    speedMul: 1.3,
  ),
  CarType(
    name: 'Truck',
    style: CarStyle.truck,
    color: Color(0xFF5C6BC0),
    accent: Color(0xFFE5544B),
    sprite: 'car_truck.png',
    width: 2.1,
    length: 5.3,
    wheelbase: 3.25,
    trackWidth: 1.72,
    gripMul: 0.9,
    steerMul: 0.82,
    driveMul: 1.12,
    speedMul: 0.95,
  ),
];

const int levelsPerCar = 30;

CarType carTypeFor(int levelIndex) =>
    carTypes[(levelIndex ~/ levelsPerCar).clamp(0, carTypes.length - 1)];

int carTierFor(int levelIndex) =>
    (levelIndex ~/ levelsPerCar).clamp(0, carTypes.length - 1);
