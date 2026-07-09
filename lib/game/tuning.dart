/// Sürüş hissi parametreleri — oyun içi ayar panelinden canlı değiştirilir.
/// İyi hissettiren değerler bulununca buradaki varsayılanlar güncellenir.
class CarTuning {
  // Direksiyon
  double maxSteerAngle = 0.72; // rad — tam kilit açısı
  double steerSpeed = 4.5; // rad/s — direksiyonu çevirme hızı
  double steerReturnSpeed = 8.5; // rad/s — merkeze dönüş hızı
  double steerSpeedSensitivity = 0.045; // hız arttıkça direksiyon kısılır

  // Güç aktarımı
  double maxForwardSpeed = 8.0; // m/s
  double maxReverseSpeed = 4.5; // m/s
  double driveForce = 80; // toplam çekiş kuvveti
  double brakeForce = 130; // toplam fren kuvveti
  double engineBrakeCoef = 10; // gaz bırakınca yavaşlama katsayısı

  // Analog pedal rampası (basınca artış / bırakınca azalış hızı, 1/s)
  double gasRampUp = 2.6; // gaz ~0.4s'de tavana
  double gasRampDown = 4.5; // bırakınca daha hızlı düşer
  double brakeRampUp = 6.0; // fren daha ani basar
  double brakeRampDown = 8.0;

  // Lastik
  double tireGrip = 1.6; // kare başına söndürülen yanal hız — düşükse kayar

  // Kamera — araca yakın takip (yüksek zoom = araç büyük görünür)
  double baseZoom = 24;
  double zoomOutPerSpeed = 0.35; // hız başına uzaklaşma
  double maxZoomOut = 4.0; // azami uzaklaşma (zoom biriminde)
  double cameraLookAhead = 0.35; // s — hız yönünde ileri bakış
  double cameraFollowSpeed = 5;
}
