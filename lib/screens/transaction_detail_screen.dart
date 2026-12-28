import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/skeleton_loading.dart';
import '../widgets/product_image.dart';
import 'receipt_screen.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

class TransactionDetailScreen extends StatefulWidget {
  const TransactionDetailScreen({required this.transaction, super.key});

  final SaleTransaction transaction;

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  late SaleTransaction _trx;
  AppSettings _settings = const AppSettings();
  Map<String, Product> _productsById = const {};
  bool _loadingMeta = true;
  bool _busy = false;

  ShopRepository get _repo => context.read<ShopRepository>();

  @override
  void initState() {
    super.initState();
    _trx = widget.transaction;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMeta());
  }

  Future<void> _loadMeta() async {
    try {
      final productIds = [
        for (final item in _trx.items)
          if (item.productId != null && item.productId!.isNotEmpty)
            item.productId!,
      ];
      final results = await Future.wait<Object>([
        _repo.getSettings(),
        _repo.getProductsByIds(productIds),
      ]);
      if (!mounted) return;
      setState(() {
        _settings = results[0] as AppSettings;
        _productsById = results[1] as Map<String, Product>;
        _loadingMeta = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMeta = false);
    }
  }

  Future<void> _refreshTrx() async {
    final id = _trx.id;
    if (id == null) return;
    final updated = await _repo.getTransactionById(id);
    final productIds = [
      for (final item in (updated ?? _trx).items)
        if (item.productId != null && item.productId!.isNotEmpty)
          item.productId!,
    ];
    final products = await _repo.getProductsByIds(productIds);
    if (!mounted) return;
    setState(() {
      if (updated != null) _trx = updated;
      _productsById = products;
    });
  }

  Future<void> _changeQty(int index, int delta) async {
    if (_busy || _trx.status == 'canceled' || _trx.id == null) return;
    final item = _trx.items[index];
    final nextQty = item.quantity + delta;
    if (nextQty <= 0) {
      await _removeItem(index);
      return;
    }

    var allowNegativeStock = false;
    if (delta > 0 && item.productId != null) {
      final product = _productsById[item.productId!];
      if (product != null && product.stock < delta) {
        if (!_settings.asksOnZeroStock) {
          _showToast('Stok tidak cukup', isError: true);
          return;
        }
        final ok = await _confirmNegativeStock(item.productName, product.stock);
        if (!ok || !mounted) return;
        allowNegativeStock = true;
      }
    }

    final lines = [
      for (var i = 0; i < _trx.items.length; i++)
        CartLine(
          productId: _trx.items[i].productId,
          productName: _trx.items[i].productName,
          quantity: i == index ? nextQty : _trx.items[i].quantity,
          unitPrice: _trx.items[i].unitPrice,
          unitCost: _trx.items[i].unitCost,
          costPriceMissing: _trx.items[i].costPriceMissing,
        ),
    ];

    await _applyEdit(lines, allowNegativeStock: allowNegativeStock);
  }

  Future<void> _removeItem(int index) async {
    if (_busy || _trx.status == 'canceled' || _trx.id == null) return;
    if (_trx.items.length <= 1) {
      _showToast('Minimal 1 item · pakai Batalkan', isError: true);
      return;
    }
    final lines = [
      for (var i = 0; i < _trx.items.length; i++)
        if (i != index)
          CartLine(
            productId: _trx.items[i].productId,
            productName: _trx.items[i].productName,
            quantity: _trx.items[i].quantity,
            unitPrice: _trx.items[i].unitPrice,
            unitCost: _trx.items[i].unitCost,
            costPriceMissing: _trx.items[i].costPriceMissing,
          ),
    ];
    await _applyEdit(lines, allowNegativeStock: false);
  }

  Future<void> _applyEdit(
    List<CartLine> lines, {
    required bool allowNegativeStock,
  }) async {
    setState(() => _busy = true);
    try {
      await _repo.editTransaction(
        _trx.id!,
        lines,
        allowNegativeStock: allowNegativeStock,
      );
      await _refreshTrx();
      if (mounted) _showToast('Transaksi diperbarui');
    } on StateError catch (e) {
      if (mounted) _showToast(e.message, isError: true);
    } catch (_) {
      if (mounted) _showToast('Gagal mengubah transaksi', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmNegativeStock(String name, int stock) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stok kurang'),
        content: Text('$name sisa $stock. Tetap tambah?'),
        actions: [
          PressScale(
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Batal'),
            ),
          ),
          PressScale(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
              ),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Tetap tambah'),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _confirmCancelTwoStep() async {
    if (_busy || _trx.status == 'canceled' || _trx.id == null) return;

    final step1 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan transaksi?'),
        content: const Text('Stok barang akan dikembalikan.'),
        actions: [
          PressScale(
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Tidak'),
            ),
          ),
          PressScale(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
              ),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Lanjut'),
            ),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Yakin batalkan ${_trx.code}?'),
        content: const Text('Status akan menjadi Dibatalkan.'),
        actions: [
          PressScale(
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Kembali'),
            ),
          ),
          PressScale(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: AppColors.red,
                foregroundColor: AppColors.white,
              ),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Ya, Batalkan'),
            ),
          ),
        ],
      ),
    );
    if (step2 != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _repo.cancelTransaction(_trx.id!);
      await _refreshTrx();
      if (mounted) _showToast('Transaksi dibatalkan');
    } catch (_) {
      if (mounted) _showToast('Gagal membatalkan', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openReceipt() {
    final result = CheckoutResult(
      transactionId: _trx.id ?? '',
      trxCode: _trx.code,
      paymentMethod: _trx.paymentMethod,
      totalAmount: _trx.total,
      amountReceived: _trx.amountReceived,
      changeAmount: _trx.changeAmount,
      createdAt: _trx.createdAt,
      items: [
        for (final item in _trx.items)
          CartLine(
            productId: item.productId,
            productName: item.productName,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            unitCost: item.unitCost,
            costPriceMissing: item.costPriceMissing,
          ),
      ],
      settings: _settings,
    );
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ReceiptScreen(result: result)),
    );
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.red : AppColors.forest,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;
    final canceled = _trx.status == 'canceled';

    return Scaffold(
      appBar: AppBar(
        title: Text(_trx.code),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: StatusBadge(status: _trx.status)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(horizontalPad, 6, horizontalPad, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  canceled ? 'Total (Dibatalkan)' : 'Total Transaksi',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatRupiah(_trx.total),
                    style: TextStyle(
                      color: canceled ? Colors.black45 : AppColors.deepForest,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      decoration: canceled ? TextDecoration.lineThrough : null,
                      fontFeatures: _tabular,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _metaRow(
                  'Waktu',
                  _trx.createdAt.isEmpty
                      ? '—'
                      : formatTanggalJamIsoIndonesia(_trx.createdAt),
                ),
                const SizedBox(height: 4),
                _metaRow(
                  'Metode',
                  _trx.paymentMethod == 'non_tunai' ? 'Non-tunai' : 'Tunai',
                ),
                if (_trx.paymentMethod == 'tunai') ...[
                  const SizedBox(height: 4),
                  _metaRow('Diterima', formatRupiah(_trx.amountReceived)),
                  const SizedBox(height: 4),
                  _metaRow('Kembalian', formatRupiah(_trx.changeAmount)),
                ],
                if (_trx.editedAt != null) ...[
                  const SizedBox(height: 4),
                  _metaRow(
                    'Waktu edit',
                    formatTanggalJamIsoIndonesia(_trx.editedAt!),
                  ),
                ],
                if (_trx.canceledAt != null) ...[
                  const SizedBox(height: 4),
                  _metaRow(
                    'Dibatalkan',
                    formatTanggalJamIsoIndonesia(_trx.canceledAt!),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daftar Barang (${_trx.items.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_busy || _loadingMeta)
                const SkeletonLoadingBlock(
                  width: 18,
                  height: 18,
                  label: '',
                  radius: 9,
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _trx.items.length; i++) ...[
            _TransactionItemCard(
              item: _trx.items[i],
              imageBase64: _trx.items[i].productId == null
                  ? null
                  : _productsById[_trx.items[i].productId!]?.imageBase64,
              imageAssetPath: _trx.items[i].productId == null
                  ? null
                  : _productsById[_trx.items[i].productId!]?.imageAssetPath,
              category: _trx.items[i].productId == null
                  ? 'Umum'
                  : _productsById[_trx.items[i].productId!]?.category ?? 'Umum',
              editable: !canceled && !_busy,
              onDecrement: () => _changeQty(i, -1),
              onIncrement: () => _changeQty(i, 1),
              onDelete: () => _removeItem(i),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          PressScale(
            child: OutlinedButton.icon(
              onPressed: ButtonFeedback.delayed(_openReceipt),
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Lihat Struk'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: AppColors.forest,
                backgroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.forest),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          if (!canceled) ...[
            const SizedBox(height: 10),
            PressScale(
              child: OutlinedButton.icon(
                onPressed: ButtonFeedback.delayed(
                  _busy ? null : _confirmCancelTwoStep,
                ),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Batalkan'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: AppColors.red,
                  backgroundColor: AppColors.white,
                  side: const BorderSide(color: AppColors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value) => Row(
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Colors.black54,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.deepForest,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ),
    ],
  );
}

class _TransactionItemCard extends StatelessWidget {
  const _TransactionItemCard({
    required this.item,
    required this.imageBase64,
    this.imageAssetPath,
    this.category = 'Umum',
    required this.editable,
    required this.onDecrement,
    required this.onIncrement,
    required this.onDelete,
  });

  final TransactionItem item;
  final String? imageBase64;
  final String? imageAssetPath;
  final String category;
  final bool editable;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.card,
    ),
    child: Column(
      children: [
        Row(
          children: [
            ProductImage(
              imageBase64: imageBase64,
              imageAssetPath: imageAssetPath,
              category: category,
              width: 54,
              height: 54,
              iconSize: 22,
              borderRadius: BorderRadius.circular(12),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.deepForest,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.quantity} × ${formatRupiah(item.unitPrice)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                      fontFeatures: _tabular,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatRupiah(item.subtotal),
                style: const TextStyle(
                  color: AppColors.deepForest,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  fontFeatures: _tabular,
                ),
              ),
            ),
          ],
        ),
        if (editable) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PressScale(
                      child: IconButton(
                        tooltip: 'Kurangi',
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        onPressed: ButtonFeedback.delayed(onDecrement),
                        icon: const Icon(
                          Icons.remove_rounded,
                          color: AppColors.forest,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 28),
                      child: Text(
                        '${item.quantity}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.deepForest,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                    PressScale(
                      child: IconButton(
                        tooltip: 'Tambah',
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        onPressed: ButtonFeedback.delayed(onIncrement),
                        icon: const Icon(
                          Icons.add_rounded,
                          color: AppColors.forest,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              PressScale(
                child: IconButton(
                  tooltip: 'Hapus item',
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  onPressed: ButtonFeedback.delayed(onDelete),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.red.withValues(alpha: 0.08),
                    foregroundColor: AppColors.red,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.status, super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'edited' => ('Diedit', AppColors.orange),
      'canceled' => ('Dibatalkan', AppColors.red),
      _ => ('Selesai', AppColors.forest),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
