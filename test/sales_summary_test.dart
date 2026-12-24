import 'package:flutter_test/flutter_test.dart';
import 'package:toko_andien/data/sales_summary.dart';

void main() {
  test('menghitung omzet, kas, pengeluaran, saldo, dan perkiraan laba', () {
    final summary = SalesSummary.fromRows(
      transactions: [
        {'id': 1, 'total': 12500, 'status': 'completed'},
        {'id': 2, 'total': 7000, 'status': 'canceled'},
      ],
      mutations: [
        {'transaction_id': 1, 'amount': 12500},
        {'transaction_id': null, 'amount': -4000},
        {
          'transaction_id': null,
          'amount': -1000,
          'source_fund': 'uang_pribadi',
        },
        {'transaction_id': 2, 'amount': 7000},
      ],
      items: [
        {
          'transaction_id': 1,
          'unit_price': 12500,
          'unit_cost': 8000,
          'quantity': 1,
        },
        {
          'transaction_id': 2,
          'unit_price': 7000,
          'unit_cost': 5000,
          'quantity': 1,
        },
      ],
    );

    expect(summary.omzet, 12500);
    expect(summary.uangMasuk, 12500);
    expect(summary.pengeluaran, 5000);
    expect(summary.saldoKas, 8500);
    expect(summary.perkiraanLaba, 4500);
  });
}
