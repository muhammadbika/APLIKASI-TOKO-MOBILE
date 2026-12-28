import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toko_andien/core/formatters.dart';
import 'package:toko_andien/core/theme/app_theme.dart';
import 'package:toko_andien/data/models.dart';
import 'package:toko_andien/data/sales_summary.dart';
import 'package:toko_andien/data/shop_repository.dart';
import 'package:toko_andien/screens/cashier_screen.dart';
import 'package:toko_andien/screens/receipt_screen.dart';

class _FakeShopRepository extends ShopRepository {
  _FakeShopRepository({
    required List<Product> products,
    this.settings = const AppSettings(),
    List<CartLine> draft = const [],
  }) : products = List<Product>.from(products),
       savedDraft = List<CartLine>.from(draft);

  List<Product> products;
  AppSettings settings;
  List<CartLine> savedDraft;
  CheckoutResult? lastCheckout;
  bool clearDraftCalled = false;

  @override
  Future<List<Product>> getProducts({bool includeArchived = false}) async =>
      products.where((p) => includeArchived || !p.isArchived).toList();

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<List<CartLine>> readCartDraft() async =>
      List<CartLine>.from(savedDraft);

  @override
  Future<void> saveCartDraft(List<CartLine> items) async {
    savedDraft = List<CartLine>.from(items);
  }

  @override
  Future<void> clearCartDraft() async {
    clearDraftCalled = true;
    savedDraft = <CartLine>[];
  }

  @override
  Future<CheckoutResult> checkoutWithReceipt({
    String? code,
    required List<CartLine> items,
    String paymentMethod = 'tunai',
    int? amountReceived,
    int? changeAmount,
    bool allowNegativeStock = false,
  }) async {
    final total = items.fold<int>(0, (sum, item) => sum + item.subtotal);
    final received = paymentMethod == 'non_tunai'
        ? total
        : (amountReceived ?? total);
    final change = paymentMethod == 'non_tunai'
        ? 0
        : (changeAmount ?? (received - total));
    var negativeWarning = false;
    for (final line in items) {
      final index = products.indexWhere((p) => p.id == line.productId);
      if (index >= 0) {
        final p = products[index];
        final nextStock = p.stock - line.quantity;
        if (nextStock < 0 && !allowNegativeStock) {
          throw StateError('Stok tidak cukup untuk ${p.name}.');
        }
        if (nextStock < 0) negativeWarning = true;
        products[index] = Product(
          id: p.id,
          name: p.name,
          category: p.category,
          unit: p.unit,
          price: p.price,
          costPrice: p.costPrice,
          stock: nextStock,
          minStock: p.minStock,
          barcode: p.barcode,
          imageBase64: p.imageBase64,
          isArchived: p.isArchived,
        );
      }
    }
    savedDraft = <CartLine>[];
    final result = CheckoutResult(
      transactionId: 'trx-1',
      trxCode: code ?? '#TRX-001',
      paymentMethod: paymentMethod,
      totalAmount: total,
      amountReceived: received,
      changeAmount: change,
      createdAt: '2026-12-25T09:05:00',
      items: List<CartLine>.unmodifiable(items),
      settings: settings,
      hasNegativeStockWarning: negativeWarning,
    );
    lastCheckout = result;
    return result;
  }

  @override
  Future<SalesSummary> getSalesSummary() async => const SalesSummary(
    omzet: 0,
    uangMasuk: 0,
    pengeluaran: 0,
    saldoKas: 0,
    perkiraanLaba: 0,
  );
}

Widget _wrapScreen(Widget child, ShopRepository repo) =>
    Provider<ShopRepository>.value(
      value: repo,
      child: MaterialApp(theme: AppTheme.light, home: child),
    );

void _useNarrowViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  test('formatTanggalJamIndonesia menampilkan tanggal dan jam HH:mm', () {
    final text = formatTanggalJamIndonesia(DateTime(2026, 12, 25, 9, 5));
    expect(text, '25 Desember 2026, 09:05');
  });

  test('buildReceiptText menyertakan identitas toko, item, dan kembalian', () {
    const result = CheckoutResult(
      transactionId: 'trx-7',
      trxCode: '#TRX-007',
      paymentMethod: 'tunai',
      totalAmount: 15000,
      amountReceived: 20000,
      changeAmount: 5000,
      createdAt: '2026-12-25T09:05:00',
      items: [
        CartLine(
          productId: 'prod-1',
          productName: 'Beras 1kg',
          quantity: 1,
          unitPrice: 15000,
          unitCost: 12000,
        ),
      ],
      settings: AppSettings(
        storeName: 'Toko Andien',
        storeAddress: 'Jl. Melati No. 3',
        storePhone: '08123456789',
        receiptNote: 'Terima kasih banyak!',
      ),
    );

    final text = buildReceiptText(result);
    expect(text, contains('TOKO ANDIEN'));
    expect(text, contains('Jl. Melati No. 3'));
    expect(text, contains('08123456789'));
    expect(text, contains('#TRX-007'));
    expect(text, contains('Beras 1kg'));
    expect(text, contains('Rp 15.000'));
    expect(text, contains('Rp 20.000'));
    expect(text, contains('Rp 5.000'));
    expect(text, contains('Terima kasih banyak!'));
  });

  testWidgets(
    'kasir 320dp menampilkan draft banner, ikon barcode sesuai setting, dan blokir stok habis',
    (tester) async {
      _useNarrowViewport(tester);
      final repo = _FakeShopRepository(
        settings: const AppSettings(barcodeEnabled: true),
        products: const [
          Product(
            id: 'prod-1',
            name: 'Indomie Goreng',
            category: 'Jajanan',
            price: 3500,
            costPrice: 2800,
            stock: 10,
            minStock: 5,
          ),
          Product(
            id: 'prod-2',
            name: 'Minyak 1L',
            category: 'Sembako',
            price: 18000,
            costPrice: 15000,
            stock: 0,
            minStock: 3,
          ),
        ],
        draft: const [
          CartLine(
            productId: 'prod-1',
            productName: 'Indomie Goreng',
            quantity: 2,
            unitPrice: 3500,
            unitCost: 2800,
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(const CashierScreen(), repo));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
      expect(find.text('Lanjutkan keranjang?'), findsOneWidget);
      expect(find.text('Habis'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(repo.clearDraftCalled, isTrue);
      expect(find.text('Lanjutkan keranjang?'), findsNothing);

      // Tapping out-of-stock item is blocked when zero_stock_rule == 'blokir'.
      await tester.tap(find.text('Minyak 1L'));
      await tester.pumpAndSettle();
      expect(find.text('Stok habis'), findsOneWidget);
      expect(find.text('Bayar →'), findsNothing);
    },
  );

  testWidgets(
    'aturan tanya mengizinkan jual stok 0 dan alur bayar -> struk berjalan di 320dp',
    (tester) async {
      _useNarrowViewport(tester);
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final repo = _FakeShopRepository(
        settings: const AppSettings(
          storeName: 'Toko Andien',
          storeAddress: 'Jl. Mawar 1',
          storePhone: '081111111',
          zeroStockRule: 'tanya',
          barcodeEnabled: false,
          printerEnabled: false,
        ),
        products: const [
          Product(
            id: 'prod-1',
            name: 'Teh Botol',
            category: 'Minuman',
            price: 5000,
            costPrice: 3500,
            stock: 0,
            minStock: 3,
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(const CashierScreen(), repo));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.qr_code_scanner_rounded), findsNothing);

      await tester.tap(find.text('Pilih'));
      await tester.pumpAndSettle();
      expect(find.text('Stok kurang'), findsOneWidget);

      await tester.tap(find.text('Tetap jual'));
      await tester.pumpAndSettle();
      expect(find.text('Bayar →'), findsOneWidget);
      expect(repo.savedDraft.length, 1);

      await tester.tap(find.text('Bayar →'));
      await tester.pumpAndSettle();

      // Payment sheet shows 2x2 quick nominal buttons and red 'Kurang' before cash entered.
      expect(find.text('Uang Pas'), findsOneWidget);
      expect(find.text('Rp 20.000'), findsOneWidget);
      expect(find.text('Rp 50.000'), findsOneWidget);
      expect(find.text('Rp 100.000'), findsOneWidget);
      expect(find.text('Kurang'), findsOneWidget);

      await tester.tap(find.text('Rp 20.000'));
      await tester.pumpAndSettle();
      expect(find.text('Kembalian'), findsOneWidget);
      expect(find.text('Rp 15.000'), findsOneWidget);

      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      expect(repo.lastCheckout, isNotNull);
      expect(repo.lastCheckout!.changeAmount, 15000);
      expect(repo.lastCheckout!.hasNegativeStockWarning, isTrue);
      expect(find.text('Transaksi berhasil'), findsOneWidget);
      expect(find.text('Perlu koreksi stok'), findsOneWidget);

      final receiptScrollable = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Salin Struk'),
        200,
        scrollable: receiptScrollable,
      );
      await tester.tap(find.text('Salin Struk'));
      await tester.pumpAndSettle();
      expect(copiedText, contains('#TRX-001'));
      expect(copiedText, contains('Rp 15.000'));

      await tester.scrollUntilVisible(
        find.text('Transaksi Baru'),
        200,
        scrollable: receiptScrollable,
      );
      await tester.tap(find.text('Transaksi Baru'));
      await tester.pumpAndSettle();
      expect(find.text('Bayar →'), findsNothing);
    },
  );
}
