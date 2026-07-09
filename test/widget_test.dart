import 'package:car_parking/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Uygulama açılıyor', (tester) async {
    await tester.pumpWidget(const CarParkingApp());
    expect(find.byType(CarParkingApp), findsOneWidget);
  });
}
