import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toko_andien/core/theme/app_theme.dart';
import 'package:toko_andien/data/models.dart';
import 'package:toko_andien/data/shop_repository.dart';
import 'package:toko_andien/screens/settings_screen.dart';

class _SettingsRepository extends ShopRepository {
  @override
  Future<AppSettings> getSettings() async => const AppSettings();

  @override
  Future<String> getCurrentUid() async => 'anonymous-device-uid-123456';

  @override
  Future<bool> hasAdjustedCatalogInitialStock() async => false;
}

void main() {
  testWidgets('Pengaturan muat rapi pada layar 320dp', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      Provider<ShopRepository>.value(
        value: _SettingsRepository(),
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Identitas Toko'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Buat Cadangan'),
      360,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Buat Cadangan'), findsOneWidget);
    expect(find.text('Pulihkan Data'), findsOneWidget);
    expect(find.text('Scan Barcode Kamera'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
