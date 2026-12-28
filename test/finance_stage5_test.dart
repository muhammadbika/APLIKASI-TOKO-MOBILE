import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toko_andien/core/theme/app_theme.dart';
import 'package:toko_andien/data/models.dart';
import 'package:toko_andien/data/sales_summary.dart';
import 'package:toko_andien/data/shop_repository.dart';
import 'package:toko_andien/screens/finance_screen.dart';
import 'package:toko_andien/screens/history_report_screen.dart';
import 'package:toko_andien/screens/transaction_detail_screen.dart';

class _FakeStage5Repository extends ShopRepository {
  _FakeStage5Repository({
    required List<SaleTransaction> transactions,
    required List<CashMutation> mutations,
    required List<Product> products,
    this.settings = const AppSettings(),
  }) : transactions = List<SaleTransaction>.from(transactions),
       mutations = List<CashMutation>.from(mutations),
       products = List<Product>.from(products);

  final List<SaleTransaction> transactions;
  final List<CashMutation> mutations;
  final List<Product> products;
  final AppSettings settings;

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<int> getCurrentCashBalance() async {
    var balance = settings.openingCash;
    for (final m in mutations) {
      if (m.affectsCashBalance) balance += m.amount;
    }
    return balance;
  }

  @override
  Future<List<CashMutation>> getCashMutations({
    DateTime? start,
    DateTime? end,
  }) async {
    final startIso = start?.toIso8601String();
    final endIso = end?.toIso8601String();
    return mutations.where((m) {
      if (startIso != null && m.createdAt.compareTo(startIso) < 0) return false;
      if (endIso != null && m.createdAt.compareTo(endIso) >= 0) return false;
      return true;
    }).toList();
  }

  @override
  Future<String> addManualCashMutation({
    required String type,
    required String kind,
    required String title,
    required int amount,
    String sourceFund = 'kas_warung',
  }) async {
    final id = 'mut-${mutations.length + 1}';
    mutations.insert(
      0,
      CashMutation(
        id: id,
        type: type,
        kind: kind,
        amount: type == 'in' ? amount : -amount,
        description: title,
        sourceFund: sourceFund,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
    return id;
  }

  @override
  Future<List<SaleTransaction>> getTransactions({
    DateTime? start,
    DateTime? end,
  }) async {
    final startIso = start?.toIso8601String();
    final endIso = end?.toIso8601String();
    return transactions.where((t) {
      if (startIso != null && t.createdAt.compareTo(startIso) < 0) return false;
      if (endIso != null && t.createdAt.compareTo(endIso) >= 0) return false;
      return true;
    }).toList();
  }

  @override
  Future<SaleTransaction?> getTransactionById(String transactionId) async {
    for (final trx in transactions) {
      if (trx.id == transactionId) return trx;
    }
    return null;
  }

  @override
  Future<Map<String, Product>> getProductsByIds(
    Iterable<String> productIds,
  ) async {
    final set = productIds.toSet();
    return {
      for (final p in products)
        if (p.id != null && set.contains(p.id)) p.id!: p,
    };
  }

  @override
  Future<FinancialReport> getFinancialReport({
    required DateTime start,
    required DateTime end,
  }) async {
    final periodTrx = await getTransactions(start: start, end: end);
    final mutUpToEnd = await getCashMutations(end: end);
    return FinancialReport.fromData(
      periodTransactions: periodTrx,
      mutationsUpToEnd: mutUpToEnd,
      periodStart: start,
      periodEnd: end,
      openingCash: settings.openingCash,
    );
  }

  @override
  Future<void> editTransaction(
    String transactionId,
    List<CartLine> items, {
    bool allowNegativeStock = false,
  }) async {
    final idx = transactions.indexWhere((t) => t.id == transactionId);
    if (idx < 0) throw StateError('Not found');
    final old = transactions[idx];
    final newTotal = items.fold<int>(0, (acc, line) => acc + line.subtotal);
    transactions[idx] = SaleTransaction(
      id: old.id,
      code: old.code,
      total: newTotal,
      paymentMethod: old.paymentMethod,
      amountReceived: old.amountReceived < newTotal
          ? newTotal
          : old.amountReceived,
      changeAmount: old.amountReceived < newTotal
          ? 0
          : old.amountReceived - newTotal,
      status: 'edited',
      createdAt: old.createdAt,
      editedAt: DateTime.now().toIso8601String(),
      items: [
        for (final line in items)
          TransactionItem(
            transactionId: transactionId,
            productId: line.productId,
            productName: line.productName,
            quantity: line.quantity,
            unitPrice: line.unitPrice,
            unitCost: line.unitCost,
            costPriceMissing: line.costPriceMissing,
          ),
      ],
    );
    final mIdx = mutations.indexWhere((m) => m.transactionId == transactionId);
    if (mIdx >= 0) {
      final oldM = mutations[mIdx];
      mutations[mIdx] = CashMutation(
        id: oldM.id,
        transactionId: oldM.transactionId,
        type: 'in',
        kind: 'sale',
        amount: newTotal,
        description: '${oldM.description} (diedit)',
        createdAt: oldM.createdAt,
      );
    }
  }

  @override
  Future<void> cancelTransaction(String transactionId) async {
    final idx = transactions.indexWhere((t) => t.id == transactionId);
    if (idx < 0) throw StateError('Not found');
    final old = transactions[idx];
    transactions[idx] = SaleTransaction(
      id: old.id,
      code: old.code,
      total: old.total,
      paymentMethod: old.paymentMethod,
      amountReceived: old.amountReceived,
      changeAmount: old.changeAmount,
      status: 'canceled',
      createdAt: old.createdAt,
      canceledAt: DateTime.now().toIso8601String(),
      items: old.items,
    );
    mutations.removeWhere((m) => m.transactionId == transactionId);
  }
}

Widget _wrap(Widget child, ShopRepository repo) =>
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
  test(
    'FinancialReport memisahkan omzet, uang masuk, belanja stok, operasional, saldo kas, dan laba',
    () {
      final start = DateTime(2026, 12, 25);
      final end = DateTime(2026, 12, 26);

      final report = FinancialReport.fromData(
        openingCash: 100000,
        periodStart: start,
        periodEnd: end,
        periodTransactions: [
          const SaleTransaction(
            id: 't1',
            code: '#TRX-001',
            total: 25000,
            status: 'completed',
            createdAt: '2026-12-25T09:00:00',
            items: [
              TransactionItem(
                transactionId: 't1',
                productId: 'p1',
                productName: 'Beras 1kg',
                quantity: 1,
                unitPrice: 15000,
                unitCost: 12000,
              ),
              TransactionItem(
                transactionId: 't1',
                productId: 'p2',
                productName: 'Kerupuk',
                quantity: 2,
                unitPrice: 5000,
                unitCost: 0,
                costPriceMissing: true,
              ),
            ],
          ),
          const SaleTransaction(
            id: 't2',
            code: '#TRX-002',
            total: 10000,
            status: 'canceled',
            createdAt: '2026-12-25T10:00:00',
            items: [
              TransactionItem(
                transactionId: 't2',
                productId: 'p1',
                productName: 'Beras 1kg',
                quantity: 1,
                unitPrice: 10000,
                unitCost: 8000,
              ),
            ],
          ),
        ],
        mutationsUpToEnd: const [
          CashMutation(
            id: 'm0',
            type: 'in',
            kind: 'manual_in',
            amount: 20000,
            description: 'Kemarin',
            createdAt: '2026-12-24T18:00:00',
          ),
          CashMutation(
            id: 'm1',
            transactionId: 't1',
            type: 'in',
            kind: 'sale',
            amount: 25000,
            description: 'Penjualan #TRX-001',
            createdAt: '2026-12-25T09:00:00',
          ),
          CashMutation(
            id: 'm2',
            type: 'out',
            kind: 'stock_purchase',
            amount: -40000,
            description: 'Belanja stok: Beras',
            createdAt: '2026-12-25T11:00:00',
          ),
          CashMutation(
            id: 'm3',
            type: 'out',
            kind: 'operational',
            amount: -5000,
            description: 'Plastik',
            createdAt: '2026-12-25T12:00:00',
          ),
          CashMutation(
            id: 'm4',
            type: 'out',
            kind: 'stock_purchase',
            amount: -30000,
            description: 'Belanja pribadi',
            sourceFund: 'uang_pribadi',
            createdAt: '2026-12-25T13:00:00',
          ),
        ],
      );

      expect(report.omzet, 25000);
      expect(report.uangMasuk, 25000);
      expect(report.belanjaStok, 40000);
      expect(report.biayaOperasional, 5000);
      expect(report.totalPengeluaran, 45000);
      expect(report.saldoKasAkhir, 100000);
      expect(report.perkiraanLaba, 8000);
      expect(report.hasMissingCostPrice, isTrue);

      final summaryText = buildReportSummaryText(
        report: report,
        storeName: 'Toko Andien',
        periodLabel: '25 Des 2026',
      );
      expect(summaryText, contains('Omzet'));
      expect(summaryText, contains('Belanja Stok'));
      expect(summaryText, contains('Operasional'));
      expect(summaryText, contains('* Ada barang belum isi modal'));
    },
  );

  testWidgets('FinanceScreen 320dp menampilkan saldo kas dan input Masuk', (
    tester,
  ) async {
    _useNarrowViewport(tester);
    final nowIso = DateTime.now().toIso8601String();
    final repo = _FakeStage5Repository(
      settings: const AppSettings(openingCash: 50000),
      transactions: const [],
      products: const [],
      mutations: [
        CashMutation(
          id: 'm1',
          type: 'out',
          kind: 'operational',
          amount: -10000,
          description: 'Listrik',
          createdAt: nowIso,
        ),
      ],
    );

    await tester.pumpWidget(_wrap(const FinanceScreen(), repo));
    await tester.pumpAndSettle();

    expect(find.text('Saldo Kas'), findsOneWidget);
    expect(find.text('Rp 40.000'), findsOneWidget);
    expect(find.text('Listrik'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Modal Tambah');
    await tester.enterText(find.byType(TextFormField).last, '25000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Modal Tambah'), findsOneWidget);
    expect(find.text('Rp 65.000'), findsOneWidget);
  });

  testWidgets(
    'HistoryReportScreen dan TransactionDetailScreen mendukung edit qty, batal 2 langkah, dan salin ringkasan di 320dp',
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

      final nowIso = DateTime.now().toIso8601String();
      final trx = SaleTransaction(
        id: 't1',
        code: '#TRX-001',
        total: 10000,
        paymentMethod: 'tunai',
        amountReceived: 20000,
        changeAmount: 10000,
        status: 'completed',
        createdAt: nowIso,
        items: const [
          TransactionItem(
            transactionId: 't1',
            productId: 'p1',
            productName: 'Teh Botol',
            quantity: 2,
            unitPrice: 5000,
            unitCost: 3500,
          ),
        ],
      );
      final repo = _FakeStage5Repository(
        transactions: [trx],
        mutations: [
          CashMutation(
            id: 'sale_t1',
            transactionId: 't1',
            type: 'in',
            kind: 'sale',
            amount: 10000,
            description: 'Penjualan #TRX-001',
            createdAt: nowIso,
          ),
        ],
        products: const [
          Product(
            id: 'p1',
            name: 'Teh Botol',
            price: 5000,
            costPrice: 3500,
            stock: 8,
          ),
        ],
      );

      await tester.pumpWidget(_wrap(const HistoryReportScreen(), repo));
      await tester.pumpAndSettle();

      expect(find.text('#TRX-001'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget);

      await tester.tap(find.text('#TRX-001'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Diedit'), findsOneWidget);
      expect(find.text('Rp 15.000'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Batalkan'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan transaksi?'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Yakin batalkan #TRX-001?'), findsOneWidget);

      await tester.tap(find.text('Ya, Batalkan'));
      await tester.pumpAndSettle();
      expect(find.text('Dibatalkan'), findsWidgets);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Omzet'), findsOneWidget);
      expect(find.text('Perkiraan Laba'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Salin Ringkasan'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Salin Ringkasan'));
      await tester.pumpAndSettle();
      expect(copiedText, contains('LAPORAN TOKO ANDIEN'));
      expect(copiedText, contains('Omzet'));
    },
  );

  testWidgets('TransactionDetailScreen mendukung hapus item jika >1 item', (
    tester,
  ) async {
    _useNarrowViewport(tester);
    final nowIso = DateTime.now().toIso8601String();
    final trx = SaleTransaction(
      id: 't1',
      code: '#TRX-002',
      total: 15000,
      status: 'completed',
      createdAt: nowIso,
      items: const [
        TransactionItem(
          transactionId: 't1',
          productId: 'p1',
          productName: 'Kopi',
          quantity: 1,
          unitPrice: 5000,
          unitCost: 3000,
        ),
        TransactionItem(
          transactionId: 't1',
          productId: 'p2',
          productName: 'Gula',
          quantity: 1,
          unitPrice: 10000,
          unitCost: 8000,
        ),
      ],
    );
    final repo = _FakeStage5Repository(
      transactions: [trx],
      mutations: [
        CashMutation(
          id: 'sale_t1',
          transactionId: 't1',
          type: 'in',
          kind: 'sale',
          amount: 15000,
          description: 'Penjualan #TRX-002',
          createdAt: nowIso,
        ),
      ],
      products: const [
        Product(id: 'p1', name: 'Kopi', price: 5000, stock: 5),
        Product(id: 'p2', name: 'Gula', price: 10000, stock: 5),
      ],
    );

    await tester.pumpWidget(
      _wrap(TransactionDetailScreen(transaction: trx), repo),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Kopi'), findsNothing);
    expect(find.text('Gula'), findsOneWidget);
    expect(find.text('Diedit'), findsOneWidget);
  });
}
