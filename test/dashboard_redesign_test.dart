import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toko_andien/core/theme/app_theme.dart';
import 'package:toko_andien/data/models.dart';
import 'package:toko_andien/data/sales_summary.dart';
import 'package:toko_andien/data/shop_repository.dart';
import 'package:toko_andien/screens/main_shell.dart';

class _FakeDashboardRepository extends ShopRepository {
  _FakeDashboardRepository({
    this.balance = 125000,
    List<Product> products = const [],
    List<SaleTransaction> transactions = const [],
  }) : products = List<Product>.from(products),
       transactions = List<SaleTransaction>.from(transactions);

  final AppSettings settings = const AppSettings(storeName: 'Toko Andien');
  int balance;
  final List<Product> products;
  final List<SaleTransaction> transactions;

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<int> getCurrentCashBalance() async => balance;

  @override
  Future<List<Product>> getProducts({bool includeArchived = false}) async =>
      products;

  @override
  Future<List<SaleTransaction>> getTransactions({
    DateTime? start,
    DateTime? end,
  }) async => transactions;

  @override
  Future<FinancialReport> getFinancialReport({
    required DateTime start,
    required DateTime end,
  }) async => FinancialReport.fromData(
    periodTransactions: transactions,
    mutationsUpToEnd: const [],
    periodStart: start,
    periodEnd: end,
    openingCash: balance,
  );

  @override
  Future<String> addManualCashMutation({
    required String type,
    required String kind,
    required String title,
    required int amount,
    String sourceFund = 'kas_warung',
  }) async {
    balance += type == 'in' ? amount : -amount;
    return 'mut-1';
  }

  @override
  Future<List<CartLine>> readCartDraft() async => const [];

  @override
  Future<List<CashMutation>> getCashMutations({
    DateTime? start,
    DateTime? end,
  }) async => const [];

  @override
  Future<String> getCurrentUid() async => 'test-uid';

  @override
  Future<bool> hasAdjustedCatalogInitialStock() async => true;
}

void main() {
  testWidgets(
    'Beranda redesign tampil rapi di layar 320dp tanpa overflow dan menampilkan empty state',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeDashboardRepository(
        balance: 0,
        products: const [
          Product(
            id: 'p1',
            name: 'Beras',
            price: 15000,
            stock: 2,
            minStock: 5,
          ),
        ],
      );

      await tester.pumpWidget(
        Provider<ShopRepository>.value(
          value: repo,
          child: MaterialApp(theme: AppTheme.light, home: const MainShell()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Halo, Toko Andien'), findsOneWidget);
      expect(find.text('Selamat datang kembali!'), findsOneWidget);
      expect(find.text('Saldo Kas'), findsOneWidget);
      expect(find.text('Top Up'), findsOneWidget);
      expect(find.text('Kasir'), findsOneWidget);
      expect(find.text('Keuangan'), findsOneWidget);
      expect(find.text('Barang'), findsOneWidget);
      expect(find.text('Laporan'), findsOneWidget);
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Ringkasan Hari Ini'), findsOneWidget);
      expect(find.text('Transaksi Terakhir'), findsOneWidget);
      expect(find.text('Belum ada transaksi hari ini'), findsOneWidget);
      expect(find.text('Mulai bertransaksi di menu Kasir.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Top Up di Beranda memperbarui Saldo Kas tanpa overflow di 390dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeDashboardRepository(balance: 50000);

    await tester.pumpWidget(
      Provider<ShopRepository>.value(
        value: repo,
        child: MaterialApp(theme: AppTheme.light, home: const MainShell()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Rp 50.000'), findsWidgets);

    await tester.tap(find.text('Top Up'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextFormField).first, '25000');
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(repo.balance, 75000);
    expect(find.text('Rp 75.000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
