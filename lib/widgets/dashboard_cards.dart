import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/rupiah_formatter.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/sales_summary.dart';
import '../data/shop_repository.dart';
import '../screens/transaction_detail_screen.dart';
import 'app_lottie.dart';

import 'button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

enum DashboardPeriod { today, week, month }

extension DashboardPeriodLabel on DashboardPeriod {
  String get label => switch (this) {
    DashboardPeriod.today => 'Hari Ini',
    DashboardPeriod.week => '7 Hari',
    DashboardPeriod.month => 'Bulan Ini',
  };

  (DateTime, DateTime) dateRange() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return switch (this) {
      DashboardPeriod.today => (
        todayStart,
        todayStart.add(const Duration(days: 1)),
      ),
      DashboardPeriod.week => (
        todayStart.subtract(const Duration(days: 6)),
        todayStart.add(const Duration(days: 1)),
      ),
      DashboardPeriod.month => (
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 1),
      ),
    };
  }
}

/// Subtle green decorative waves for the top-right header area and bottom nav backdrop.
class DashboardBackdropWaves extends StatelessWidget {
  const DashboardBackdropWaves({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _BackdropWavesPainter(),
      child: const SizedBox.expand(),
    ),
  );
}

class _BackdropWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Top-right soft mint wave
    final topPath = Path()
      ..moveTo(size.width * 0.42, 0)
      ..quadraticBezierTo(
        size.width * 0.56,
        size.height * 0.14,
        size.width * 0.78,
        size.height * 0.10,
      )
      ..quadraticBezierTo(
        size.width * 0.92,
        size.height * 0.08,
        size.width,
        size.height * 0.16,
      )
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      topPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0x55A7E4BC), Color(0x22DDF6E6)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.2)),
    );

    // Bottom layered green waves behind floating navigation bar
    final bottomBack = Path()
      ..moveTo(0, size.height - 118)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height - 142,
        size.width * 0.48,
        size.height - 112,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height - 84,
        size.width,
        size.height - 128,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(bottomBack, Paint()..color = const Color(0x66B2E6C5));

    final bottomFront = Path()
      ..moveTo(0, size.height - 88)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height - 118,
        size.width * 0.62,
        size.height - 88,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height - 70,
        size.width,
        size.height - 102,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      bottomFront,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x998AD7A8), Color(0xBB3DB972)],
        ).createShader(Rect.fromLTWH(0, size.height - 130, size.width, 130)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CashBalanceCard extends StatelessWidget {
  const CashBalanceCard({
    required this.balance,
    required this.onTopUp,
    super.key,
  });

  final int balance;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A8548), Color(0xFF046C3B)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.26),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle decorative circles & leaf accents matching reference card
          Positioned(
            right: -18,
            bottom: -36,
            child: Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surface.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 88,
            bottom: -24,
            child: Icon(
              Icons.eco_rounded,
              size: 72,
              color: const Color(0xFF014726).withValues(alpha: 0.32),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/topupsaldologo.png',
                  width: 50,
                  height: 50,
                  fit: BoxFit.contain,
                  cacheWidth: 192,
                  cacheHeight: 192,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.storefront_rounded,
                    color: AppColors.accentMint,
                    size: 50,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saldo Kas',
                        style: TextStyle(
                          color: AppColors.surface.withValues(alpha: 0.9),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatRupiah(balance),
                            maxLines: 1,
                            style: const TextStyle(
                              color: AppColors.surface,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: const Color(0xFFF3FBF5),
                  borderRadius: BorderRadius.circular(999),
                  child: PressScale(
                    child: InkWell(
                      onTap: ButtonFeedback.delayed(onTopUp),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                color: AppColors.surface,
                                size: 14,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Tambah Saldo',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({
    required this.onCashier,
    required this.onFinance,
    super.key,
  });

  final VoidCallback onCashier;
  final VoidCallback onFinance;

  @override
  Widget build(BuildContext context) {
    final items = [
      _QuickItem(
        'Kasir',
        Icons.point_of_sale_rounded,
        onCashier,
        primary: true,
      ),
      _QuickItem('Keuangan', Icons.account_balance_wallet_rounded, onFinance),
    ];

    return Row(
      children: [
        Expanded(child: _QuickCard(item: items[0])),
        const SizedBox(width: 12),
        Expanded(child: _QuickCard(item: items[1])),
      ],
    );
  }
}

class _QuickItem {
  const _QuickItem(this.label, this.icon, this.onTap, {this.primary = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({required this.item});

  final _QuickItem item;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    final foreground = item.primary ? AppColors.white : AppColors.deepForest;
    final iconBackground = item.primary
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFE8F6EC);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: item.primary
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF23B66D),
                  Color(0xFF087A45),
                  Color(0xFF05643A),
                ],
              )
            : null,
        color: item.primary ? null : AppColors.surface,
        border: item.primary
            ? null
            : Border.all(color: AppColors.secondary.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: item.primary
                ? AppColors.primary.withValues(alpha: 0.24)
                : AppColors.primary.withValues(alpha: 0.12),
            blurRadius: item.primary ? 16 : 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (!item.primary)
            Positioned(
              right: -15,
              bottom: -24,
              child: Container(
                width: 118,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F6EC).withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(40),
                ),
              ),
            ),
          Material(
            color: Colors.transparent,
            child: PressScale(
              child: InkWell(
                onTap: ButtonFeedback.delayed(item.onTap),
                child: SizedBox(
                  height: 78,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: iconBackground,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(item.icon, color: foreground, size: 25),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              item.label,
                              maxLines: 1,
                              style: TextStyle(
                                color: foreground,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: item.primary
                                ? Colors.white.withValues(alpha: 0.18)
                                : const Color(0xFFDDF3E4),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: item.primary
                                ? AppColors.white
                                : AppColors.secondary,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PeriodSummaryCard extends StatelessWidget {
  const PeriodSummaryCard({
    required this.report,
    required this.period,
    required this.onPeriodChanged,
    super.key,
  });

  final FinancialReport report;
  final DashboardPeriod period;
  final ValueChanged<DashboardPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: AppShadows.card,
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 30,
            child: CustomPaint(painter: _CardBottomWavePainter()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.accentMint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bar_chart_rounded,
                        color: AppColors.primary,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Ringkasan ${period.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    PressScale(
                      child: PopupMenuButton<DashboardPeriod>(
                        onSelected: ButtonFeedback.delayedValue(
                          onPeriodChanged,
                        ),
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        itemBuilder: (_) => [
                          for (final item in DashboardPeriod.values)
                            PopupMenuItem(
                              value: item,
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontWeight: item == period
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: item == period
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentMint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                period.label,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.primary,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetric(
                        icon: Icons.shopping_cart_rounded,
                        iconColor: AppColors.primary,
                        label: 'Transaksi',
                        value: '${report.transactionCount}',
                      ),
                    ),
                    const _MetricDivider(),
                    Expanded(
                      child: _SummaryMetric(
                        icon: Icons.payments_rounded,
                        iconColor: AppColors.secondary,
                        label: 'Total Penjualan',
                        value: formatRupiah(report.omzet),
                      ),
                    ),
                    const _MetricDivider(),
                    Expanded(
                      child: _SummaryMetric(
                        icon: Icons.trending_up_rounded,
                        iconColor: report.perkiraanLaba >= 0
                            ? AppColors.secondary
                            : AppColors.red,
                        label: 'Keuntungan',
                        value: formatRupiah(report.perkiraanLaba),
                      ),
                    ),
                  ],
                ),
                if (report.hasMissingCostPrice) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softOrange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        '* Ada barang belum isi modal',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _CardBottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.45)
      ..quadraticBezierTo(
        size.width * 0.3,
        0,
        size.width * 0.6,
        size.height * 0.55,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.9,
        size.width,
        size.height * 0.25,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x44C8EED6));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 52,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: AppColors.border,
  );
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      const SizedBox(height: 8),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          maxLines: 1,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            fontFeatures: _tabular,
          ),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

class RecentTransactionsCard extends StatelessWidget {
  const RecentTransactionsCard({
    required this.transactions,
    required this.onSeeAll,
    required this.onTapTransaction,
    super.key,
  });

  final List<SaleTransaction> transactions;
  final VoidCallback onSeeAll;
  final ValueChanged<SaleTransaction> onTapTransaction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      boxShadow: AppShadows.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.accentMint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Transaksi Terakhir',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            PressScale(
              child: TextButton(
                onPressed: ButtonFeedback.delayed(onSeeAll),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 17),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (transactions.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 6, 4, 8),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppLottie(
                    asset: 'assets/lottie/empty_transactions.json',
                    fallbackIcon: Icons.receipt_long_outlined,
                    fallbackColor: AppColors.primary,
                    size: 148,
                    repeat: true,
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Belum ada transaksi hari ini',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Mulai bertransaksi di menu Kasir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              children: [
                for (var i = 0; i < transactions.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  _DashboardTrxRow(
                    transaction: transactions[i],
                    onTap: ButtonFeedback.delayedRequired(
                      () => onTapTransaction(transactions[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );
}

class _DashboardTrxRow extends StatelessWidget {
  const _DashboardTrxRow({required this.transaction, required this.onTap});

  final SaleTransaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canceled = transaction.status == 'canceled';
    final date = DateTime.tryParse(transaction.createdAt)?.toLocal();
    final timeStr = date == null ? '—' : formatJamIndonesia(date);

    return PressScale(
      child: InkWell(
        onTap: ButtonFeedback.delayed(onTap),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: canceled ? AppColors.softRed : AppColors.accentMint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  canceled
                      ? Icons.cancel_outlined
                      : transaction.paymentMethod == 'non_tunai'
                      ? Icons.qr_code_2_rounded
                      : Icons.receipt_long_rounded,
                  size: 19,
                  color: canceled ? AppColors.red : AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        fontFeatures: _tabular,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeStr,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontFeatures: _tabular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(transaction.total),
                    style: TextStyle(
                      color: canceled
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      decoration: canceled ? TextDecoration.lineThrough : null,
                      fontFeatures: _tabular,
                    ),
                  ),
                  const SizedBox(height: 3),
                  StatusBadge(status: transaction.status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TopUpCashSheet extends StatefulWidget {
  const TopUpCashSheet({super.key});

  @override
  State<TopUpCashSheet> createState() => _TopUpCashSheetState();
}

class _TopUpCashSheetState extends State<TopUpCashSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  static const _quickAmounts = [20000, 50000, 100000, 200000];

  void _fillAmount(int value) {
    final text = formatRupiahInput(value);
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final value = parseRupiahToInt(_amount.text);
    if (value <= 0) return;
    setState(() => _saving = true);
    try {
      await context.read<ShopRepository>().addManualCashMutation(
        type: 'in',
        kind: 'manual_in',
        title: _note.text.trim().isEmpty
            ? 'Tambah Saldo Cepat'
            : _note.text.trim(),
        amount: value,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menambah saldo kas'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tambah Saldo Cepat',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      PressScale(
                        child: IconButton(
                          onPressed: ButtonFeedback.delayed(
                            _saving ? null : () => Navigator.pop(context),
                          ),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [const RupiahInputFormatter()],
                    validator: (v) =>
                        parseRupiahToInt(v ?? '') <= 0 ? 'Nominal wajib' : null,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      fontFeatures: _tabular,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Nominal',
                      hintText: 'Pilih atau ketik nominal',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Nominal cepat',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final value in _quickAmounts)
                        PressScale(
                          child: OutlinedButton(
                            onPressed: ButtonFeedback.delayed(
                              _saving ? null : () => _fillAmount(value),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(formatRupiah(value)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan',
                      hintText: 'Contoh: Uang Keuntungan Penjualan Lain',
                    ),
                  ),
                  const SizedBox(height: 16),
                  PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(_saving ? null : _save),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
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
    );
  }
}
