import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/rupiah_formatter.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/product_image.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({
    required this.items,
    required this.imageBase64ByProductId,
    this.imageAssetPathByProductId = const {},
    this.categoryByProductId = const {},
    required this.allowNegativeStock,
    super.key,
  });

  final List<CartLine> items;
  final Map<String, String?> imageBase64ByProductId;
  final Map<String, String?> imageAssetPathByProductId;
  final Map<String, String> categoryByProductId;
  final bool allowNegativeStock;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final _cashController = TextEditingController();
  String _paymentMethod = 'tunai';
  bool _saving = false;

  int get _total =>
      widget.items.fold<int>(0, (sum, item) => sum + item.subtotal);

  int get _received => parseRupiahToInt(_cashController.text);

  int get _change => _received - _total;

  bool get _canSubmit =>
      !_saving && (_paymentMethod == 'non_tunai' || _received >= _total);

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  void _setCash(int amount) {
    _cashController.text = formatRupiahInput(amount);
    _cashController.selection = TextSelection.collapsed(
      offset: _cashController.text.length,
    );
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final repository = context.read<ShopRepository>();
    await HapticFeedback.lightImpact();
    setState(() => _saving = true);
    try {
      final result = await repository.checkoutWithReceipt(
        items: widget.items,
        paymentMethod: _paymentMethod,
        amountReceived: _paymentMethod == 'tunai' ? _received : _total,
        changeAmount: _paymentMethod == 'tunai' ? _change : 0,
        allowNegativeStock: widget.allowNegativeStock,
      );
      if (mounted) Navigator.pop(context, result);
    } on ArgumentError catch (e) {
      _showError(e.message?.toString() ?? 'Data pembayaran tidak valid');
    } on StateError catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Gagal menyimpan transaksi');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.red),
      );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isCash = _paymentMethod == 'tunai';
    final enough = _received >= _total;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    6,
                    horizontalPad - 8,
                    4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pembayaran',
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
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      4,
                      horizontalPad,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.deepForest,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Total Tagihan',
                                style: TextStyle(
                                  color: AppColors.white.withValues(
                                    alpha: 0.78,
                                  ),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  formatRupiah(_total),
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: _tabular,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 82,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: widget.items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final item = widget.items[index];
                              final imageBase64 = item.productId == null
                                  ? null
                                  : widget.imageBase64ByProductId[item
                                        .productId];
                              return SizedBox(
                                width: 68,
                                child: Column(
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        ProductImage(
                                          imageBase64: imageBase64,
                                          imageAssetPath: item.productId == null
                                              ? null
                                              : widget
                                                    .imageAssetPathByProductId[item
                                                    .productId],
                                          category: item.productId == null
                                              ? 'Umum'
                                              : widget.categoryByProductId[item
                                                        .productId] ??
                                                    'Umum',
                                          width: 54,
                                          height: 54,
                                          iconSize: 22,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        Positioned(
                                          right: -4,
                                          top: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.orange,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '${item.quantity}x',
                                              style: const TextStyle(
                                                color: AppColors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                fontFeatures: _tabular,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.productName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.deepForest,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _methodButton(
                                label: 'Tunai',
                                icon: Icons.payments_outlined,
                                selected: isCash,
                                onTap: ButtonFeedback.delayedRequired(
                                  () =>
                                      setState(() => _paymentMethod = 'tunai'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _methodButton(
                                label: 'Non-tunai',
                                subtitle: 'QRIS / Transfer',
                                icon: Icons.qr_code_2_rounded,
                                selected: !isCash,
                                onTap: ButtonFeedback.delayedRequired(
                                  () => setState(
                                    () => _paymentMethod = 'non_tunai',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (isCash) ...[
                          TextField(
                            controller: _cashController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [const RupiahInputFormatter()],
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.deepForest,
                              fontFeatures: _tabular,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Uang diterima',
                              hintText: '0',
                              prefixText: 'Rp ',
                              prefixStyle: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.forest,
                              ),
                              suffixIcon: _cashController.text.isEmpty
                                  ? null
                                  : PressScale(
                                      child: IconButton(
                                        tooltip: 'Hapus',
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 48,
                                              height: 48,
                                            ),
                                        onPressed: ButtonFeedback.delayed(() {
                                          _cashController.clear();
                                          setState(() {});
                                        }),
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                                    ),
                              filled: true,
                              fillColor: AppColors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _quickAmountButton('Uang Pas', _total),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _quickAmountButton('Rp 20.000', 20000),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _quickAmountButton('Rp 50.000', 50000),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _quickAmountButton('Rp 100.000', 100000),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: (enough ? AppColors.forest : AppColors.red)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color:
                                    (enough ? AppColors.forest : AppColors.red)
                                        .withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  enough
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.error_outline_rounded,
                                  color: enough
                                      ? AppColors.forest
                                      : AppColors.red,
                                  size: 26,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    enough ? 'Kembalian' : 'Kurang',
                                    style: TextStyle(
                                      color: enough
                                          ? AppColors.forest
                                          : AppColors.red,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Flexible(
                                  flex: 2,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      formatRupiah(
                                        enough ? _change : _total - _received,
                                      ),
                                      style: TextStyle(
                                        color: enough
                                            ? AppColors.forest
                                            : AppColors.red,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: _tabular,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AppColors.forest.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.qr_code_2_rounded,
                                    color: AppColors.forest,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'QRIS / Transfer',
                                        style: TextStyle(
                                          color: AppColors.deepForest,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Nominal pas',
                                        style: TextStyle(
                                          color: Colors.black54,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (widget.allowNegativeStock) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.orange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.orange,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Stok kurang · perlu koreksi',
                                    style: TextStyle(
                                      color: AppColors.orange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    4,
                    horizontalPad,
                    14,
                  ),
                  child: PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        _canSubmit ? _submit : null,
                      ),
                      icon: Icon(
                        _saving
                            ? Icons.hourglass_top_rounded
                            : Icons.check_rounded,
                      ),
                      label: Text(_saving ? 'Menyimpan…' : 'Simpan Transaksi'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: AppColors.orange,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor: AppColors.border,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _methodButton({
    required String label,
    String? subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? AppColors.forest : AppColors.white,
    borderRadius: BorderRadius.circular(14),
    child: PressScale(
      child: InkWell(
        onTap: ButtonFeedback.delayed(onTap),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? AppColors.white : AppColors.forest,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? AppColors.white
                            : AppColors.deepForest,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? AppColors.white.withValues(alpha: 0.8)
                              : Colors.black54,
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _quickAmountButton(String label, int amount) {
    final selected = _cashController.text.isNotEmpty && _received == amount;
    return PressScale(
      child: OutlinedButton(
        onPressed: ButtonFeedback.delayed(() => _setCash(amount)),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: selected
              ? AppColors.forest.withValues(alpha: 0.12)
              : AppColors.white,
          foregroundColor: selected ? AppColors.deepForest : AppColors.forest,
          side: BorderSide(
            color: selected ? AppColors.forest : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ),
    );
  }
}
