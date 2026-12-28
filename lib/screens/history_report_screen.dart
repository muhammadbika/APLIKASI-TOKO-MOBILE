import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/sales_summary.dart';
import '../data/shop_repository.dart';
import '../widgets/app_lottie.dart';
import '../widgets/skeleton_loading.dart';
import 'transaction_detail_screen.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

enum _PeriodMode { daily, monthly }

class HistoryReportScreen extends StatefulWidget {
  const HistoryReportScreen({
    this.initialTab = 0,
    this.showBackButton = true,
    this.refreshToken = 0,
    super.key,
  });

  final int initialTab;
  final bool showBackButton;
  final int refreshToken;

  @override
  State<HistoryReportScreen> createState() => _HistoryReportScreenState();
}

class _HistoryReportScreenState extends State<HistoryReportScreen> {
  final _search = TextEditingController();
  late int _activeTab;

  _PeriodMode _historyMode = _PeriodMode.daily;
  DateTime _historyAnchor = _today();
  List<SaleTransaction> _transactions = const [];
  bool _loadingHistory = true;
  String? _historyError;

  _PeriodMode _reportMode = _PeriodMode.daily;
  DateTime _reportAnchor = _today();
  FinancialReport? _report;
  List<SaleTransaction> _trendTransactions = const [];
  String _storeName = 'Toko Andien';
  bool _loadingReport = true;
  String? _reportError;

  ShopRepository get _repo => context.read<ShopRepository>();

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadHistory();
      _loadReport();
    });
  }

  @override
  void didUpdateWidget(covariant HistoryReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadHistory();
      _loadReport();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  (DateTime, DateTime) _rangeFor(_PeriodMode mode, DateTime anchor) {
    if (mode == _PeriodMode.daily) {
      final start = DateTime(anchor.year, anchor.month, anchor.day);
      return (start, start.add(const Duration(days: 1)));
    }
    return (
      DateTime(anchor.year, anchor.month, 1),
      DateTime(anchor.year, anchor.month + 1, 1),
    );
  }

  String _labelFor(_PeriodMode mode, DateTime anchor) =>
      mode == _PeriodMode.daily
      ? formatTanggalPendekIndonesia(anchor)
      : formatBulanTahunIndonesia(anchor);

  DateTime _shift(_PeriodMode mode, DateTime anchor, int step) =>
      mode == _PeriodMode.daily
      ? DateTime(anchor.year, anchor.month, anchor.day + step)
      : DateTime(anchor.year, anchor.month + step, 1);

  Future<void> _loadHistory() async {
    if (!mounted) return;
    setState(() {
      _loadingHistory = true;
      _historyError = null;
    });
    final (start, end) = _rangeFor(_historyMode, _historyAnchor);
    try {
      final list = await _repo.getTransactions(start: start, end: end);
      if (!mounted) return;
      setState(() {
        _transactions = list;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingHistory = false;
        _historyError = 'Gagal memuat riwayat';
      });
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() {
      _loadingReport = true;
      _reportError = null;
    });
    final (start, end) = _rangeFor(_reportMode, _reportAnchor);
    final trendEnd = DateTime(
      _reportAnchor.year,
      _reportAnchor.month,
      _reportAnchor.day + 1,
    );
    final trendStart = trendEnd.subtract(const Duration(days: 7));
    try {
      final results = await Future.wait<Object>([
        _repo.getFinancialReport(start: start, end: end),
        _repo.getSettings(),
        _repo.getTransactions(start: trendStart, end: trendEnd),
      ]);
      if (!mounted) return;
      setState(() {
        _report = results[0] as FinancialReport;
        _storeName = (results[1] as AppSettings).storeName;
        _trendTransactions = results[2] as List<SaleTransaction>;
        _loadingReport = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingReport = false;
        _reportError = 'Gagal memuat laporan';
      });
    }
  }

  Future<void> _pickDate({required bool isReport}) async {
    final initial = isReport ? _reportAnchor : _historyAnchor;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isReport) {
        _reportAnchor = picked;
      } else {
        _historyAnchor = picked;
      }
    });
    if (isReport) {
      await _loadReport();
    } else {
      await _loadHistory();
    }
  }

  List<SaleTransaction> get _filteredTransactions {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _transactions;
    return _transactions.where((trx) {
      if (trx.code.toLowerCase().contains(query)) return true;
      return trx.items.any(
        (item) => item.productName.toLowerCase().contains(query),
      );
    }).toList();
  }

  Future<void> _openDetail(SaleTransaction trx) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionDetailScreen(transaction: trx),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await Future.wait([_loadHistory(), _loadReport()]);
  }

  Future<void> _copySummary() async {
    final report = _report;
    if (report == null) return;
    final text = buildReportSummaryText(
      report: report,
      storeName: _storeName,
      periodLabel: _labelFor(_reportMode, _reportAnchor),
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Ringkasan disalin'),
          backgroundColor: AppColors.forest,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat & Laporan'),
        automaticallyImplyLeading: widget.showBackButton,
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 10),
            child: _SegmentedSwitch(
              leftLabel: 'Riwayat',
              rightLabel: 'Laporan',
              isRight: _activeTab == 1,
              onChanged: (isRight) =>
                  setState(() => _activeTab = isRight ? 1 : 0),
            ),
          ),
          Expanded(
            child: _activeTab == 0
                ? _buildHistoryTab(horizontalPad)
                : _buildReportTab(horizontalPad),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(double horizontalPad) {
    final items = _filteredTransactions;
    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 28),
      children: [
        _PeriodControls(
          mode: _historyMode,
          label: _labelFor(_historyMode, _historyAnchor),
          onModeChanged: (mode) {
            if (_historyMode == mode) return;
            setState(() => _historyMode = mode);
            _loadHistory();
          },
          onPrev: () {
            setState(
              () => _historyAnchor = _shift(_historyMode, _historyAnchor, -1),
            );
            _loadHistory();
          },
          onNext: () {
            setState(
              () => _historyAnchor = _shift(_historyMode, _historyAnchor, 1),
            );
            _loadHistory();
          },
          onPickDate: () => _pickDate(isReport: false),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari Kode Transaksi (#TRX/barang)',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : PressScale(
                    child: IconButton(
                      tooltip: 'Hapus',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: ButtonFeedback.delayed(() {
                        _search.clear();
                        setState(() {});
                      }),
                    ),
                  ),
            filled: true,
            fillColor: AppColors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        const SizedBox(height: 12),
        if (_loadingHistory)
          const SkeletonHistoryRows(itemCount: 5)
        else if (_historyError != null)
          _ErrorView(message: _historyError!, onRetry: _loadHistory)
        else if (items.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const AppLottie(
                  asset: 'assets/lottie/no_data.json',
                  fallbackIcon: Icons.receipt_long_outlined,
                  fallbackColor: AppColors.forest,
                  size: 130,
                  repeat: false,
                ),
                const SizedBox(height: 8),
                Text(
                  'Belum ada transaksi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < items.length; i++) ...[
            _TransactionCard(
              transaction: items[i],
              onTap: ButtonFeedback.delayedRequired(
                () => _openDetail(items[i]),
              ),
            ),
            if (i < items.length - 1)
              const Divider(height: 1, thickness: 1, color: AppColors.border),
          ],
      ],
    );
  }

  Widget _buildReportTab(double horizontalPad) {
    final report = _report;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PeriodControls(
            mode: _reportMode,
            label: _labelFor(_reportMode, _reportAnchor),
            onModeChanged: (mode) {
              if (_reportMode == mode) return;
              setState(() => _reportMode = mode);
              _loadReport();
            },
            onPrev: () {
              setState(
                () => _reportAnchor = _shift(_reportMode, _reportAnchor, -1),
              );
              _loadReport();
            },
            onNext: () {
              setState(
                () => _reportAnchor = _shift(_reportMode, _reportAnchor, 1),
              );
              _loadReport();
            },
            onPickDate: () => _pickDate(isReport: true),
          ),
          const SizedBox(height: 12),
          if (_loadingReport)
            const SkeletonReportGrid()
          else if (_reportError != null || report == null)
            _ErrorView(
              message: _reportError ?? 'Gagal memuat laporan',
              onRetry: _loadReport,
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final tileWidth = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: _ReportValueTile(
                        label: 'Omzet',
                        amount: report.omzet,
                        detail: '${report.transactionCount} transaksi',
                        icon: Icons.point_of_sale_outlined,
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _ReportValueTile(
                        label: 'Uang Masuk',
                        amount: report.uangMasuk,
                        icon: Icons.south_west_rounded,
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _ReportValueTile(
                        label: 'Pengeluaran',
                        amount: report.totalPengeluaran,
                        detail:
                            'Stok ${formatRupiah(report.belanjaStok)}\nOps ${formatRupiah(report.biayaOperasional)}',
                        icon: Icons.north_east_rounded,
                        accent: AppColors.orange,
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _ReportValueTile(
                        label: 'Saldo Kas',
                        amount: report.saldoKasAkhir,
                        icon: Icons.account_balance_wallet_outlined,
                      ),
                    ),
                    SizedBox(
                      width: constraints.maxWidth,
                      child: _ReportValueTile(
                        label: 'Perkiraan Laba',
                        amount: report.perkiraanLaba,
                        detail: report.hasMissingCostPrice
                            ? 'Ada barang belum isi modal'
                            : 'Modal terjual ${formatRupiah(report.modalBarangTerjual)}',
                        icon: Icons.trending_up_outlined,
                        accent: report.perkiraanLaba < 0
                            ? AppColors.red
                            : AppColors.forest,
                        prominent: true,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            _SalesTrendChart(
              transactions: _trendTransactions,
              anchor: _reportAnchor,
            ),
            if (report.canceledCount > 0) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  '${report.canceledCount} transaksi dibatalkan (dikecualikan)',
                  style: const TextStyle(
                    color: AppColors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            PressScale(
              child: FilledButton.icon(
                onPressed: ButtonFeedback.delayed(_copySummary),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Salin Ringkasan'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportValueTile extends StatelessWidget {
  const _ReportValueTile({
    required this.label,
    required this.amount,
    required this.icon,
    this.detail,
    this.accent = AppColors.forest,
    this.prominent = false,
  });

  final String label;
  final int amount;
  final String? detail;
  final IconData icon;
  final Color accent;
  final bool prominent;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 100),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
      boxShadow: AppShadows.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiah(amount),
              maxLines: 1,
              style: TextStyle(
                color: AppColors.deepForest,
                fontSize: prominent ? 25 : 17,
                fontWeight: FontWeight.w800,
                fontFeatures: _tabular,
              ),
            ),
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(
            detail!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 10,
              height: 1.25,
              fontFeatures: _tabular,
            ),
          ),
        ],
      ],
    ),
  );
}

class _SalesTrendChart extends StatelessWidget {
  const _SalesTrendChart({required this.transactions, required this.anchor});

  final List<SaleTransaction> transactions;
  final DateTime anchor;

  @override
  Widget build(BuildContext context) {
    final start = DateTime(anchor.year, anchor.month, anchor.day - 6);
    final values = List<int>.filled(7, 0);
    for (final transaction in transactions) {
      if (transaction.status == 'canceled') continue;
      final created = DateTime.tryParse(transaction.createdAt)?.toLocal();
      if (created == null) continue;
      final day = DateTime(created.year, created.month, created.day);
      final index = day.difference(start).inDays;
      if (index >= 0 && index < values.length) {
        values[index] += transaction.total;
      }
    }
    final maxValue = values.fold<int>(
      0,
      (max, value) => value > max ? value : max,
    );
    const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tren Penjualan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 116,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < values.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: 20,
                                height: maxValue == 0
                                    ? 3
                                    : (82 * values[i] / maxValue)
                                          .clamp(3, 82)
                                          .toDouble(),
                                decoration: BoxDecoration(
                                  color: AppColors.forest,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            dayNames[start.add(Duration(days: i)).weekday - 1],
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedSwitch extends StatelessWidget {
  const _SegmentedSwitch({
    required this.leftLabel,
    required this.rightLabel,
    required this.isRight,
    required this.onChanged,
  });

  final String leftLabel;
  final String rightLabel;
  final bool isRight;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Expanded(
          child: _segButton(
            label: leftLabel,
            selected: !isRight,
            onTap: ButtonFeedback.delayedRequired(() => onChanged(false)),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: _segButton(
            label: rightLabel,
            selected: isRight,
            onTap: ButtonFeedback.delayedRequired(() => onChanged(true)),
          ),
        ),
      ],
    ),
  );

  Widget _segButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? AppColors.forest : Colors.transparent,
    borderRadius: BorderRadius.circular(12),
    child: PressScale(
      child: InkWell(
        onTap: ButtonFeedback.delayed(onTap),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.white : AppColors.forest,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PeriodControls extends StatelessWidget {
  const _PeriodControls({
    required this.mode,
    required this.label,
    required this.onModeChanged,
    required this.onPrev,
    required this.onNext,
    required this.onPickDate,
  });

  final _PeriodMode mode;
  final String label;
  final ValueChanged<_PeriodMode> onModeChanged;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          PressScale(
            child: ChoiceChip(
              label: const Text('Harian'),
              selected: mode == _PeriodMode.daily,
              showCheckmark: false,
              selectedColor: AppColors.forest,
              backgroundColor: AppColors.white,
              side: BorderSide(
                color: mode == _PeriodMode.daily
                    ? AppColors.forest
                    : AppColors.border,
              ),
              labelStyle: TextStyle(
                color: mode == _PeriodMode.daily
                    ? AppColors.white
                    : AppColors.forest,
                fontWeight: FontWeight.w600,
              ),
              onSelected: ButtonFeedback.delayedValue(
                (_) => onModeChanged(_PeriodMode.daily),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PressScale(
            child: ChoiceChip(
              label: const Text('Bulanan'),
              selected: mode == _PeriodMode.monthly,
              showCheckmark: false,
              selectedColor: AppColors.forest,
              backgroundColor: AppColors.white,
              side: BorderSide(
                color: mode == _PeriodMode.monthly
                    ? AppColors.forest
                    : AppColors.border,
              ),
              labelStyle: TextStyle(
                color: mode == _PeriodMode.monthly
                    ? AppColors.white
                    : AppColors.forest,
                fontWeight: FontWeight.w600,
              ),
              onSelected: ButtonFeedback.delayedValue(
                (_) => onModeChanged(_PeriodMode.monthly),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            PressScale(
              child: IconButton(
                tooltip: 'Sebelumnya',
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                onPressed: ButtonFeedback.delayed(onPrev),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ),
            Expanded(
              child: PressScale(
                child: InkWell(
                  onTap: ButtonFeedback.delayed(onPickDate),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 16,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: AppColors.deepForest,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                fontFeatures: _tabular,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            PressScale(
              child: IconButton(
                tooltip: 'Berikutnya',
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                onPressed: ButtonFeedback.delayed(onNext),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({required this.transaction, required this.onTap});

  final SaleTransaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canceled = transaction.status == 'canceled';
    final date = DateTime.tryParse(transaction.createdAt)?.toLocal();
    final timeStr = date == null ? '—' : formatJamIndonesia(date);
    final names = transaction.items.map((e) => e.productName).join(', ');

    return Material(
      color: Colors.transparent,
      child: PressScale(
        child: InkWell(
          onTap: ButtonFeedback.delayed(onTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        transaction.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.deepForest,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(status: transaction.status),
                  ],
                ),
                const SizedBox(height: 6),
                if (names.isNotEmpty)
                  Text(
                    '${transaction.items.length} item · $names',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      transaction.paymentMethod == 'non_tunai'
                          ? Icons.qr_code_2_rounded
                          : Icons.payments_outlined,
                      size: 16,
                      color: AppColors.forest,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '$timeStr · ${transaction.paymentMethod == 'non_tunai' ? 'Non-tunai' : 'Tunai'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatRupiah(transaction.total),
                        style: TextStyle(
                          color: canceled
                              ? Colors.black45
                              : AppColors.deepForest,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          decoration: canceled
                              ? TextDecoration.lineThrough
                              : null,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 40),
        const SizedBox(height: 8),
        Text(message),
        const SizedBox(height: 10),
        PressScale(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: ButtonFeedback.delayed(onRetry),
            child: const Text('Coba lagi'),
          ),
        ),
      ],
    ),
  );
}
