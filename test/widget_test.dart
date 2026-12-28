import 'package:flutter_test/flutter_test.dart';
import 'package:toko_andien/main.dart';

void main() {
  testWidgets('displays the four main navigation tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const TokoAndienApp());

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Barang'), findsOneWidget);
    expect(find.text('Laporan'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Kasir'), findsNothing);
  });
}
