import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/rupiah_formatter.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/app_lottie.dart';
import '../widgets/skeleton_loading.dart';
import 'history_report_screen.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

enum _MutationPeriod { today, week, month }

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({this.refreshToken = 0, super.key});

  final int refreshToken;

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  _MutationPeriod _period = _MutationPeriod.today;
  int _cashBalance = 0;
  List<CashMutation> _mutations = const [];
  bool _loading = true;
  String? _loadError;

  ShopRepository get _repo => context.read<ShopRepository>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void didUpdateWidget(covariant FinanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadData();
    }
  }

  (DateTime, DateTime) _dateRange(_MutationPeriod period) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return switch (period) {
      _MutationPeriod.today => (
        todayStart,
        todayStart.add(const Duration(days: 1)),
      ),
      _MutationPeriod.week => (
        todayStart.subtract(const Duration(days: 6)),
        todayStart.add(const Duration(days: 1)),
      ),
      _MutationPeriod.month => (
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 1),
      ),
    };
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      if (_mutations.isEmpty && _loadError == null) _loading = true;
      _loadError = null;
    });
    final (start, end) = _dateRange(_period);
    try {
      final results = await Future.wait<Object>([
        _repo.getCurrentCashBalance(),
        _repo.getCashMutations(start: start, end: end),
      ]);
      if (!mounted) return;
      setState(() {
        _cashBalance = results[0] as int;
        _mutations = results[1] as List<CashMutation>;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Gagal memuat keuangan';
      });
    }
  }

  int get _periodIn => _mutations
      .where((m) => m.affectsCashBalance && m.amount > 0)
      .fold<int>(0, (acc, m) => acc + m.amount);

  int get _periodOut => _mutations
      .where((m) => m.affectsCashBalance && m.amount < 0)
      .fold<int>(0, (acc, m) => acc + (-m.amount));

  Future<void> _openManualSheet(String type) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ManualMutationSheet(type: type),
    );
    if (saved == true && mounted) {
      await _loadData();
    }
  }

  Future<void> _openHistoryReport(int initialTab) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => HistoryReportScreen(initialTab: initialTab),
      ),
    );
    if (mounted) await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Keuangan')),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 28),
          children: [
            _BalanceHeroCard(
              balance: _cashBalance,
              periodIn: _periodIn,
              periodOut: _periodOut,
              periodLabel: _periodLabel(_period),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        () => _openManualSheet('in'),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Masuk'),
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.forest,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        () => _openManualSheet('out'),
                      ),
                      icon: const Icon(Icons.remove_rounded),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Keluar'),
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.orange,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.receipt_long_rounded,
                    label: 'Riwayat',
                    color: AppColors.forest,
                    onTap: ButtonFeedback.delayedRequired(
                      () => _openHistoryReport(0),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.bar_chart_rounded,
                    label: 'Laporan',
                    color: AppColors.orange,
                    onTap: ButtonFeedback.delayedRequired(
                      () => _openHistoryReport(1),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Mutasi Kas', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _periodChip('Hari Ini', _MutationPeriod.today),
                  const SizedBox(width: 8),
                  _periodChip('Minggu', _MutationPeriod.week),
                  const SizedBox(width: 8),
                  _periodChip('Bulan', _MutationPeriod.month),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: SkeletonLoadingList(
                  itemCount: 3,
                  itemHeight: 58,
                  leadingSize: 34,
                  gap: 0,
                  card: false,
                ),
              )
            else if (_loadError != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.red,
                      size: 38,
                    ),
                    const SizedBox(height: 8),
                    Text(_loadError!),
                    const SizedBox(height: 10),
                    PressScale(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(120, 48),
                        ),
                        onPressed: ButtonFeedback.delayed(_loadData),
                        child: const Text('Coba lagi'),
                      ),
                    ),
                  ],
                ),
              )
            else if (_mutations.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 36),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.card,
                ),
                child: Column(
                  children: [
                    const AppLottie(
                      asset: 'assets/lottie/empty.json',
                      fallbackIcon: Icons.account_balance_wallet_outlined,
                      fallbackColor: AppColors.forest,
                      size: 54,
                      repeat: false,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada mutasi',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              )
            else
              for (var i = 0; i < _mutations.length; i++) ...[
                _MutationTile(mutation: _mutations[i]),
                if (i < _mutations.length - 1)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border,
                  ),
              ],
          ],
        ),
      ),
    );
  }

  String _periodLabel(_MutationPeriod period) => switch (period) {
    _MutationPeriod.today => 'Hari Ini',
    _MutationPeriod.week => '7 Hari',
    _MutationPeriod.month => 'Bulan Ini',
  };

  Widget _periodChip(String label, _MutationPeriod value) {
    final selected = _period == value;
    return PressScale(
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.forest,
        backgroundColor: AppColors.white,
        side: BorderSide(color: selected ? AppColors.forest : AppColors.border),
        labelStyle: TextStyle(
          color: selected ? AppColors.white : AppColors.forest,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        onSelected: ButtonFeedback.delayedValue((_) {
          if (_period == value) return;
          setState(() => _period = value);
          _loadData();
        }),
      ),
    );
  }
}

class _BalanceHeroCard extends StatelessWidget {
  const _BalanceHeroCard({
    required this.balance,
    required this.periodIn,
    required this.periodOut,
    required this.periodLabel,
  });

  final int balance;
  final int periodIn;
  final int periodOut;
  final String periodLabel;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
      boxShadow: AppShadows.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(
              'assets/images/topupsaldologo.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
              cacheWidth: 96,
              cacheHeight: 96,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.forest,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Saldo Kas',
                style: TextStyle(
                  color: AppColors.deepForest,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                periodLabel,
                style: const TextStyle(
                  color: AppColors.forest,
                  fontSize: 11,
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
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(balance),
              maxLines: 1,
              style: const TextStyle(
                color: AppColors.deepForest,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                fontFeatures: _tabular,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _miniStat(
                icon: Icons.arrow_downward_rounded,
                label: 'Masuk',
                amount: formatRupiah(periodIn),
                iconColor: AppColors.forest,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _miniStat(
                icon: Icons.arrow_upward_rounded,
                label: 'Keluar',
                amount: formatRupiah(periodOut),
                iconColor: AppColors.orange,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _miniStat({
    required IconData icon,
    required String label,
    required String amount,
    required Color iconColor,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.card,
    ),
    child: Row(
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  amount,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.deepForest,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    fontFeatures: _tabular,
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

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    child: TextButton.icon(
      onPressed: ButtonFeedback.delayed(onTap),
      icon: Icon(icon, color: color, size: 19),
      label: Text(label),
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        alignment: Alignment.centerLeft,
        foregroundColor: AppColors.deepForest,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    ),
  );
}

class _MutationTile extends StatelessWidget {
  const _MutationTile({required this.mutation});

  final CashMutation mutation;

  @override
  Widget build(BuildContext context) {
    final isIn = mutation.amount >= 0;
    final (icon, categoryLabel, accent) = _categoryVisual(mutation.kind, isIn);
    final date = DateTime.tryParse(mutation.createdAt)?.toLocal();
    final timeLabel = date == null
        ? ''
        : '${formatTanggalPendekIndonesia(date)} · ${formatJamIndonesia(date)}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mutation.description.isEmpty
                      ? categoryLabel
                      : mutation.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.deepForest,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      categoryLabel,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (timeLabel.isNotEmpty)
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                          fontFeatures: _tabular,
                        ),
                      ),
                    if (!mutation.affectsCashBalance)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Text(
                          'Uang Pribadi',
                          style: TextStyle(
                            color: Colors.black54,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${isIn ? '+' : '−'} ${formatRupiah(mutation.amount.abs())}',
                style: TextStyle(
                  color: accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFeatures: _tabular,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  (IconData, String, Color) _categoryVisual(String kind, bool isIn) =>
      switch (kind) {
        'sale' => (Icons.point_of_sale_rounded, 'Kasir', AppColors.forest),
        'stock_purchase' => (
          Icons.local_shipping_outlined,
          'Belanja Stok',
          AppColors.orange,
        ),
        'operational' => (Icons.bolt_rounded, 'Operasional', AppColors.orange),
        'manual_in' => (Icons.savings_outlined, 'Modal', AppColors.forest),
        'cash_correction' => (
          Icons.tune_rounded,
          'Koreksi',
          isIn ? AppColors.forest : AppColors.orange,
        ),
        _ => (
          isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          isIn ? 'Masuk' : 'Operasional',
          isIn ? AppColors.forest : AppColors.orange,
        ),
      };
}

class _ManualMutationSheet extends StatefulWidget {
  const _ManualMutationSheet({required this.type});

  final String type;

  @override
  State<_ManualMutationSheet> createState() => _ManualMutationSheetState();
}

class _ManualMutationSheetState extends State<_ManualMutationSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  late String _kind;
  bool _saving = false;

  bool get _isIn => widget.type == 'in';

  List<(String, String)> get _categories => _isIn
      ? const [('Modal', 'manual_in'), ('Koreksi', 'cash_correction')]
      : const [
          ('Operasional', 'operational'),
          ('Belanja Stok', 'stock_purchase'),
          ('Koreksi', 'cash_correction'),
        ];

  @override
  void initState() {
    super.initState();
    _kind = _categories.first.$2;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final amountValue = parseRupiahToInt(_amount.text);
    if (amountValue <= 0) return;

    setState(() => _saving = true);
    try {
      await context.read<ShopRepository>().addManualCashMutation(
        type: widget.type,
        kind: _kind,
        title: _title.text.trim(),
        amount: amountValue,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyimpan mutasi'),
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
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final accent = _isIn ? AppColors.forest : AppColors.orange;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(horizontalPad, 10, horizontalPad, 18),
            child: Form(
              key: _form,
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isIn ? 'Catat Masuk' : 'Catat Keluar',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      PressScale(
                        child: IconButton(
                          tooltip: 'Tutup',
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          onPressed: ButtonFeedback.delayed(
                            _saving ? null : () => Navigator.pop(context),
                          ),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _title,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Judul wajib' : null,
                    decoration: InputDecoration(
                      labelText: 'Judul',
                      hintText: _isIn ? 'Modal tambahan' : 'Listrik / plastik',
                      prefixIcon: const Icon(Icons.edit_note_rounded),
                      filled: true,
                      fillColor: AppColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [const RupiahInputFormatter()],
                    validator: (v) {
                      final n = parseRupiahToInt(v ?? '');
                      return n <= 0 ? 'Nominal wajib > 0' : null;
                    },
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.deepForest,
                      fontFeatures: _tabular,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Nominal',
                      prefixText: 'Rp ',
                      prefixIcon: const Icon(Icons.payments_outlined),
                      filled: true,
                      fillColor: AppColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Kategori',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (label, value) in _categories)
                        PressScale(
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _kind == value,
                            showCheckmark: false,
                            selectedColor: accent,
                            backgroundColor: AppColors.white,
                            side: BorderSide(
                              color: _kind == value ? accent : AppColors.border,
                            ),
                            labelStyle: TextStyle(
                              color: _kind == value
                                  ? AppColors.white
                                  : AppColors.deepForest,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: ButtonFeedback.delayedValue(
                              (_) => setState(() => _kind = value),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(_saving ? null : _save),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: accent,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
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
