class SalesSummary {
  const SalesSummary({
    required this.omzet,
    required this.uangMasuk,
    required this.pengeluaran,
    required this.saldoKas,
    required this.perkiraanLaba,
  });
  final int omzet, uangMasuk, pengeluaran, saldoKas, perkiraanLaba;

  factory SalesSummary.fromRows({
    required Iterable<Map<String, Object?>> transactions,
    required Iterable<Map<String, Object?>> mutations,
    required Iterable<Map<String, Object?>> items,
  }) {
    final validIds = <int>{};
    var omzet = 0;
    for (final row in transactions) {
      if (row['status'] == 'canceled') continue;
      final id = row['id'] as int;
      validIds.add(id);
      omzet += row['total'] as int;
    }
    var uangMasuk = 0;
    var pengeluaran = 0;
    var saldoKas = 0;
    for (final row in mutations) {
      final transactionId = row['transaction_id'] as int?;
      if (transactionId != null && !validIds.contains(transactionId)) continue;
      final amount = row['amount'] as int;
      if (row['source_fund'] != 'uang_pribadi') saldoKas += amount;
      if (amount > 0) uangMasuk += amount;
      if (amount < 0) pengeluaran += -amount;
    }
    var perkiraanLaba = 0;
    for (final item in items) {
      final id = item['transaction_id'] as int;
      if (!validIds.contains(id)) continue;
      perkiraanLaba +=
          ((item['unit_price'] as int) - (item['unit_cost'] as int)) *
          (item['quantity'] as int);
    }
    return SalesSummary(
      omzet: omzet,
      uangMasuk: uangMasuk,
      pengeluaran: pengeluaran,
      saldoKas: saldoKas,
      perkiraanLaba: perkiraanLaba,
    );
  }
}
