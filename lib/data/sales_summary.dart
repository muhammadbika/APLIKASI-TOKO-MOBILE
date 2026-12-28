import '../core/formatters.dart';
import 'models.dart';

class SalesSummary {
  const SalesSummary({
    required this.omzet,
    required this.uangMasuk,
    required this.pengeluaran,
    required this.saldoKas,
    required this.perkiraanLaba,
  });

  final int omzet;
  final int uangMasuk;
  final int pengeluaran;
  final int saldoKas;
  final int perkiraanLaba;

  factory SalesSummary.fromRows({
    required Iterable<Map<String, Object?>> transactions,
    required Iterable<Map<String, Object?>> mutations,
    Iterable<Map<String, Object?>>? items,
    int openingCash = 0,
  }) {
    final validIds = <String>{};
    var omzet = 0;
    final derivedItems = <Map<String, Object?>>[];

    for (final row in transactions) {
      if (row['status'] == 'canceled') continue;
      final id = row['id']?.toString();
      if (id == null) continue;
      validIds.add(id);
      omzet += _asInt(row['total']);
      if (items == null && row['items'] is List) {
        for (final entry in row['items'] as List) {
          if (entry is Map) {
            final map = entry.map((k, v) => MapEntry(k.toString(), v));
            map['transaction_id'] = id;
            derivedItems.add(map);
          }
        }
      }
    }

    var uangMasuk = 0;
    var pengeluaran = 0;
    var saldoKas = openingCash;
    for (final row in mutations) {
      final transactionId = row['transaction_id']?.toString();
      if (transactionId != null && !validIds.contains(transactionId)) continue;
      final amount = _asInt(row['amount']);
      if (row['source_fund'] != 'uang_pribadi') saldoKas += amount;
      if (amount > 0) uangMasuk += amount;
      if (amount < 0) pengeluaran += -amount;
    }

    var perkiraanLaba = 0;
    for (final item in items ?? derivedItems) {
      final id = item['transaction_id']?.toString();
      if (id == null || !validIds.contains(id)) continue;
      perkiraanLaba +=
          (_asInt(item['unit_price']) - _asInt(item['unit_cost'])) *
          _asInt(item['quantity']);
    }

    return SalesSummary(
      omzet: omzet,
      uangMasuk: uangMasuk,
      pengeluaran: pengeluaran,
      saldoKas: saldoKas,
      perkiraanLaba: perkiraanLaba,
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}

class FinancialReport {
  const FinancialReport({
    required this.omzet,
    required this.uangMasuk,
    required this.belanjaStok,
    required this.biayaOperasional,
    required this.saldoKasAkhir,
    required this.modalBarangTerjual,
    required this.perkiraanLaba,
    required this.transactionCount,
    required this.canceledCount,
    required this.hasMissingCostPrice,
  });

  final int omzet;
  final int uangMasuk;
  final int belanjaStok;
  final int biayaOperasional;
  final int saldoKasAkhir;
  final int modalBarangTerjual;
  final int perkiraanLaba;
  final int transactionCount;
  final int canceledCount;
  final bool hasMissingCostPrice;

  int get totalPengeluaran => belanjaStok + biayaOperasional;

  factory FinancialReport.fromData({
    required Iterable<SaleTransaction> periodTransactions,
    required Iterable<CashMutation> mutationsUpToEnd,
    required DateTime periodStart,
    required DateTime periodEnd,
    int openingCash = 0,
  }) {
    final startIso = periodStart.toIso8601String();
    final endIso = periodEnd.toIso8601String();

    var omzet = 0;
    var modalTerjual = 0;
    var transactionCount = 0;
    var canceledCount = 0;
    var hasMissingCost = false;

    for (final trx in periodTransactions) {
      if (trx.status == 'canceled') {
        canceledCount++;
        continue;
      }
      transactionCount++;
      omzet += trx.total;
      for (final item in trx.items) {
        modalTerjual += item.unitCost * item.quantity;
        if (item.costPriceMissing) {
          hasMissingCost = true;
        }
      }
    }

    var uangMasuk = 0;
    var belanjaStok = 0;
    var biayaOperasional = 0;
    var saldoKasAkhir = openingCash;

    for (final m in mutationsUpToEnd) {
      if (!m.affectsCashBalance) continue;
      if (m.createdAt.compareTo(endIso) >= 0) continue;
      saldoKasAkhir += m.amount;

      if (m.createdAt.compareTo(startIso) < 0) continue;
      if (m.amount > 0) {
        uangMasuk += m.amount;
      } else if (m.amount < 0) {
        final expense = -m.amount;
        if (m.kind == 'stock_purchase') {
          belanjaStok += expense;
        } else {
          biayaOperasional += expense;
        }
      }
    }

    final perkiraanLaba = omzet - modalTerjual - biayaOperasional;

    return FinancialReport(
      omzet: omzet,
      uangMasuk: uangMasuk,
      belanjaStok: belanjaStok,
      biayaOperasional: biayaOperasional,
      saldoKasAkhir: saldoKasAkhir,
      modalBarangTerjual: modalTerjual,
      perkiraanLaba: perkiraanLaba,
      transactionCount: transactionCount,
      canceledCount: canceledCount,
      hasMissingCostPrice: hasMissingCost,
    );
  }
}

String buildReportSummaryText({
  required FinancialReport report,
  required String storeName,
  required String periodLabel,
}) {
  final buffer = StringBuffer()
    ..writeln('LAPORAN ${storeName.toUpperCase()}')
    ..writeln('Periode: $periodLabel')
    ..writeln('--------------------------------')
    ..writeln('Omzet            : ${formatRupiah(report.omzet)}')
    ..writeln('  (${report.transactionCount} transaksi aktif)')
    ..writeln('Uang Masuk       : ${formatRupiah(report.uangMasuk)}')
    ..writeln('Pengeluaran      : ${formatRupiah(report.totalPengeluaran)}')
    ..writeln('  - Belanja Stok : ${formatRupiah(report.belanjaStok)}')
    ..writeln('  - Operasional  : ${formatRupiah(report.biayaOperasional)}')
    ..writeln('Saldo Kas Akhir  : ${formatRupiah(report.saldoKasAkhir)}')
    ..writeln('--------------------------------')
    ..writeln('Modal Terjual    : ${formatRupiah(report.modalBarangTerjual)}')
    ..writeln('Perkiraan Laba   : ${formatRupiah(report.perkiraanLaba)}');
  if (report.hasMissingCostPrice) {
    buffer.writeln('* Ada barang belum isi modal');
  }
  return buffer.toString().trimRight();
}
