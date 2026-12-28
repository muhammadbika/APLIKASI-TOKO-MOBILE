import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/sales_summary.dart';
import '../data/shop_repository.dart';
import '../widgets/skeleton_loading.dart';
import '../widgets/brand_mark.dart';
import '../widgets/dashboard_cards.dart';
import 'cashier_screen.dart';
import 'finance_screen.dart';
import 'history_report_screen.dart';
import 'inventory_screen.dart';
import 'settings_screen.dart';
import 'transaction_detail_screen.dart';

import '../widgets/button_micro_interaction.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  int _homeRefreshToken = 0;
  int _reportRefreshToken = 0;
  final Set<int> _visitedTabs = <int>{0};

  static const _tabs = <_TabInfo>[
    _TabInfo('Beranda', Icons.home_outlined, Icons.home_rounded),
    _TabInfo('Barang', Icons.inventory_2_outlined, Icons.inventory_2_rounded),
    _TabInfo('Laporan', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
    _TabInfo('Pengaturan', Icons.settings_outlined, Icons.settings_rounded),
  ];

  void _selectTab(int index) => setState(() {
    _visitedTabs.add(index);
    _selectedIndex = index;
    if (index == 0) _homeRefreshToken++;
    if (index == 2) _reportRefreshToken++;
  });

  Future<void> _openCashier() async {
    await _pushCashier(startWithBarcodeScanner: false);
  }

  Future<void> _openCashierScanner() async {
    AppSettings settings;
    try {
      settings = await context.read<ShopRepository>().getSettings();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan barcode tidak tersedia')),
        );
      }
      return;
    }
    if (!mounted) return;
    if (!settings.barcodeEnabled) {
      _selectTab(3);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aktifkan Scan Barcode Kamera di Pengaturan'),
        ),
      );
      return;
    }
    await _pushCashier(startWithBarcodeScanner: true);
  }

  Future<void> _pushCashier({required bool startWithBarcodeScanner}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CashierScreen(startWithBarcodeScanner: startWithBarcodeScanner),
      ),
    );
    if (mounted) {
      setState(() => _homeRefreshToken++);
    }
  }

  Future<void> _openFinance() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const FinanceScreen()),
    );
    if (mounted) {
      setState(() => _homeRefreshToken++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: _selectedIndex == 0,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _HomeScreen(
            refreshToken: _homeRefreshToken,
            onCashier: _openCashier,
            onFinance: _openFinance,
            onSettings: () => _selectTab(3),
          ),
          _visitedTabs.contains(1)
              ? const InventoryScreen()
              : const SizedBox.shrink(),
          _visitedTabs.contains(2)
              ? HistoryReportScreen(
                  initialTab: 1,
                  showBackButton: false,
                  refreshToken: _reportRefreshToken,
                )
              : const SizedBox.shrink(),
          _visitedTabs.contains(3)
              ? const SettingsScreen(showBackButton: false)
              : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _FloatingBottomNav(
        tabs: _tabs,
        selectedIndex: _selectedIndex,
        onSelected: _selectTab,
        onScanBarcode: _openCashierScanner,
      ),
    );
  }
}

class _FloatingBottomNav extends StatelessWidget {
  const _FloatingBottomNav({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    required this.onScanBarcode,
  });

  final List<_TabInfo> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onScanBarcode;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
    child: SizedBox(
      height: 80,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotCount = tabs.length + 1;
          final scannerLeft = (constraints.maxWidth - 50) / 2;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 70,
                child: PhysicalShape(
                  clipper: const _NavDockClipper(),
                  color: AppColors.surface,
                  elevation: 9,
                  shadowColor: AppColors.primary.withValues(alpha: 0.2),
                  child: CustomPaint(
                    foregroundPainter: _NavDockBorderPainter(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: SizedBox(
                        height: 58,
                        child: LayoutBuilder(
                          builder: (context, navConstraints) {
                            final itemWidth =
                                navConstraints.maxWidth / slotCount;
                            final selectedSlot = selectedIndex < 2
                                ? selectedIndex
                                : selectedIndex + 1;
                            return Stack(
                              children: [
                                AnimatedPositioned(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOutCubic,
                                  top: 0,
                                  bottom: 0,
                                  left: itemWidth * selectedSlot + 2,
                                  width: itemWidth - 4,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: AppColors.accentMint,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    for (var slot = 0; slot < slotCount; slot++)
                                      Expanded(
                                        child: slot == 2
                                            ? const SizedBox.shrink()
                                            : _NavItem(
                                                tab:
                                                    tabs[slot < 2
                                                        ? slot
                                                        : slot - 1],
                                                selected:
                                                    (slot < 2
                                                        ? slot
                                                        : slot - 1) ==
                                                    selectedIndex,
                                                onTap:
                                                    ButtonFeedback.delayedRequired(
                                                      () => onSelected(
                                                        slot < 2
                                                            ? slot
                                                            : slot - 1,
                                                      ),
                                                    ),
                                              ),
                                      ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: scannerLeft,
                top: 0,
                width: 50,
                height: 50,
                child: _ScannerNavButton(onTap: onScanBarcode),
              ),
            ],
          );
        },
      ),
    ),
  );
}

Path _navDockPath(Size size) {
  final width = size.width;
  final height = size.height;
  final center = width / 2;
  const corner = 28.0;
  const buttonRadius = 25.0;
  const clearance = 3.5;
  const buttonCenterY = 15.0;
  final notchRadius = buttonRadius + clearance;
  final topOffset = math.sqrt(
    notchRadius * notchRadius - buttonCenterY * buttonCenterY,
  );
  final startAngle = math.atan2(-buttonCenterY, -topOffset);
  final endAngle = math.atan2(-buttonCenterY, topOffset);

  final path = Path()..moveTo(corner, 0);
  path
    ..lineTo(center - topOffset, 0)
    ..arcTo(
      Rect.fromCircle(
        center: Offset(center, buttonCenterY),
        radius: notchRadius,
      ),
      startAngle,
      endAngle - startAngle - (2 * math.pi),
      false,
    )
    ..lineTo(width - corner, 0)
    ..quadraticBezierTo(width, 0, width, corner)
    ..lineTo(width, height - corner)
    ..quadraticBezierTo(width, height, width - corner, height)
    ..lineTo(corner, height)
    ..quadraticBezierTo(0, height, 0, height - corner)
    ..lineTo(0, corner)
    ..quadraticBezierTo(0, 0, corner, 0)
    ..close();
  return path;
}

class _NavDockClipper extends CustomClipper<Path> {
  const _NavDockClipper();

  @override
  Path getClip(Size size) => _navDockPath(size);

  @override
  bool shouldReclip(covariant _NavDockClipper oldClipper) => false;
}

class _NavDockBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _navDockPath(size),
      Paint()
        ..color = AppColors.accentMint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _NavDockBorderPainter oldDelegate) => false;
}

class _ScannerNavButton extends StatelessWidget {
  const _ScannerNavButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: PressScale(
      child: Material(
        color: AppColors.deepForest,
        elevation: 5,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: ButtonFeedback.delayedRequired(onTap),
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 50,
            height: 50,
            child: Icon(
              Icons.qr_code_scanner_rounded,
              color: AppColors.white,
              size: 24,
            ),
          ),
        ),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _TabInfo tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Material(
      color: Colors.transparent,
      child: PressScale(
        child: InkWell(
          onTap: ButtonFeedback.delayed(onTap),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  color: color,
                  size: 22,
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 3,
                  width: selected ? 24 : 0,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeScreen extends StatefulWidget {
  const _HomeScreen({
    required this.refreshToken,
    required this.onCashier,
    required this.onFinance,
    required this.onSettings,
  });

  final int refreshToken;
  final VoidCallback onCashier;
  final VoidCallback onFinance;
  final VoidCallback onSettings;

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  DashboardPeriod _period = DashboardPeriod.today;
  late Future<_HomeData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void didUpdateWidget(covariant _HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _reload();
    }
  }

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  Future<_HomeData> _load() async {
    final repo = context.read<ShopRepository>();
    final (start, end) = _period.dateRange();
    final values = await Future.wait<Object>([
      repo.getSettings(),
      repo.getCurrentCashBalance(),
      repo.getFinancialReport(start: start, end: end),
      repo.getProducts(),
      repo.getTransactions(start: start, end: end),
    ]);
    final products = values[3] as List<Product>;
    return _HomeData(
      settings: values[0] as AppSettings,
      cashBalance: values[1] as int,
      report: values[2] as FinancialReport,
      lowProducts: products
          .where((product) => product.stock <= product.minStock)
          .toList(),
      transactions: (values[4] as List<SaleTransaction>).take(5).toList(),
    );
  }

  Future<void> _openTopUp() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const TopUpCashSheet(),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _openHistoryAll() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const HistoryReportScreen(initialTab: 0),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openTransactionDetail(SaleTransaction trx) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionDetailScreen(transaction: trx),
      ),
    );
    if (mounted) _reload();
  }

  void _showNotifications(List<Product> lowProducts) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notifikasi Stok',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (lowProducts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Semua stok barang aman.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: lowProducts.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (_, index) {
                      final product = lowProducts[index];
                      final depleted = product.stock <= 0;
                      return PressScale(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: depleted
                                  ? AppColors.softRed
                                  : AppColors.softOrange,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              depleted
                                  ? Icons.error_outline_rounded
                                  : Icons.warning_amber_rounded,
                              color: depleted
                                  ? AppColors.red
                                  : AppColors.orange,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          trailing: Text(
                            depleted
                                ? 'Habis'
                                : 'Sisa ${product.stock} ${product.unit}',
                            style: TextStyle(
                              color: depleted
                                  ? AppColors.red
                                  : AppColors.orange,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = MediaQuery.sizeOf(context).width <= 360 ? 14.0 : 18.0;
    return Stack(
      children: [
        const DashboardBackdropWaves(),
        SafeArea(
          bottom: false,
          child: FutureBuilder<_HomeData>(
            future: _data,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final storeName =
                  data?.settings.storeName.trim().isNotEmpty == true
                  ? data!.settings.storeName.trim()
                  : 'Toko Andien';
              final lowCount = data?.lowProducts.length ?? 0;

              return RefreshIndicator(
                onRefresh: () async => _reload(),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 112),
                  children: [
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.textPrimary.withValues(
                                  alpha: 0.08,
                                ),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const BrandMark(size: 44),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Halo, $storeName',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: AppColors.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 1),
                              const Text(
                                'Selamat datang kembali!',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        _HeaderIconButton(
                          tooltip: 'Notifikasi',
                          onPressed: ButtonFeedback.delayedRequired(
                            () => _showNotifications(
                              data?.lowProducts ?? const [],
                            ),
                          ),
                          icon: Icons.notifications_outlined,
                          badgeCount: lowCount,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.connectionState != ConnectionState.done)
                      const SkeletonHomeDashboard()
                    else if (snapshot.hasError || data == null)
                      _HomeError(onRetry: _reload)
                    else ...[
                      CashBalanceCard(
                        balance: data.cashBalance,
                        onTopUp: _openTopUp,
                      ),
                      const SizedBox(height: 16),
                      QuickAccessGrid(
                        onCashier: widget.onCashier,
                        onFinance: widget.onFinance,
                      ),
                      const SizedBox(height: 16),
                      PeriodSummaryCard(
                        report: data.report,
                        period: _period,
                        onPeriodChanged: (next) {
                          if (_period == next) return;
                          setState(() {
                            _period = next;
                            _data = _load();
                          });
                        },
                      ),
                      const SizedBox(height: 16),
                      RecentTransactionsCard(
                        transactions: data.transactions,
                        onSeeAll: _openHistoryAll,
                        onTapTransaction: _openTransactionDetail,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    this.badgeCount = 0,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;
  final int badgeCount;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: AppColors.textPrimary.withValues(alpha: 0.05),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: PressScale(
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: ButtonFeedback.delayed(onPressed),
        icon: Badge(
          isLabelVisible: badgeCount > 0,
          backgroundColor: AppColors.red,
          label: Text(
            '$badgeCount',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          child: Icon(icon, color: AppColors.textPrimary, size: 21),
        ),
      ),
    ),
  );
}

class _HomeData {
  const _HomeData({
    required this.settings,
    required this.cashBalance,
    required this.report,
    required this.lowProducts,
    required this.transactions,
  });

  final AppSettings settings;
  final int cashBalance;
  final FinancialReport report;
  final List<Product> lowProducts;
  final List<SaleTransaction> transactions;
}

class _HomeError extends StatelessWidget {
  const _HomeError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.red,
            size: 42,
          ),
          const SizedBox(height: 8),
          const Text(
            'Gagal memuat beranda',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          PressScale(
            child: OutlinedButton.icon(
              onPressed: ButtonFeedback.delayed(onRetry),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Muat ulang'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TabInfo {
  const _TabInfo(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
