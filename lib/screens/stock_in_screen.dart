import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/rupiah_formatter.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/product_image.dart';

import '../widgets/button_micro_interaction.dart';

class StockInScreen extends StatefulWidget {
  const StockInScreen({required this.product, super.key});
  final Product product;
  @override
  State<StockInScreen> createState() => _StockInScreenState();
}

class _StockInScreenState extends State<StockInScreen> {
  late final TextEditingController _cost;
  int _quantity = 1;
  bool _recordExpense = true;
  String _sourceFund = 'kas_warung';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cost = TextEditingController(
      text: widget.product.costPrice == null
          ? ''
          : formatRupiahInput(widget.product.costPrice!),
    );
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final enabled = await context
        .read<ShopRepository>()
        .getRecordStockExpense();
    if (mounted) setState(() => _recordExpense = enabled);
  }

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  int get _unitCost => parseRupiahToInt(_cost.text);

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    return Scaffold(
      appBar: AppBar(title: const Text('Stok masuk')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(narrow ? 16 : 22, 8, narrow ? 16 : 22, 24),
        children: [
          Center(
            child: ProductImage(
              imageBase64: product.imageBase64,
              imageAssetPath: product.imageAssetPath,
              category: product.category,
              width: 142,
              height: 126,
              iconSize: 46,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              product.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Center(
            child: Text(
              'Stok sekarang ${product.stock} ${product.unit}',
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          const SizedBox(height: 24),
          Text('Jumlah masuk', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _quantityButton(Icons.remove_rounded, () {
                  if (_quantity > 1) setState(() => _quantity--);
                }),
                Flexible(
                  child: Text(
                    '$_quantity ${product.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: AppColors.deepForest,
                    ),
                  ),
                ),
                _quantityButton(
                  Icons.add_rounded,
                  () => setState(() => _quantity++),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _cost,
            keyboardType: TextInputType.number,
            inputFormatters: [const RupiahInputFormatter()],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Modal per unit',
              prefixText: 'Rp ',
              prefixIcon: const Icon(Icons.payments_outlined),
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.deepForest,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.receipt_long_outlined, color: AppColors.white),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Total beli',
                    style: TextStyle(color: AppColors.white),
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      formatRupiah(_unitCost * _quantity),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            value: _recordExpense,
            onChanged: (value) async {
              setState(() => _recordExpense = value);
              await context.read<ShopRepository>().setRecordStockExpense(value);
            },
            title: const Text(
              'Catat Pengeluaran',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Default: aktif',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Text('Sumber dana', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _fundChip(
                  'Kas Warung',
                  'kas_warung',
                  Icons.storefront_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _fundChip(
                  'Uang Pribadi',
                  'uang_pribadi',
                  Icons.person_outline_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          PressScale(
            child: FilledButton.icon(
              onPressed: ButtonFeedback.delayed(_saving ? null : _save),
              icon: const Icon(Icons.add_box_outlined),
              label: Text(_saving ? 'Menyimpan…' : 'Simpan stok'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityButton(IconData icon, VoidCallback onPressed) => PressScale(
    child: IconButton.filledTonal(
      onPressed: ButtonFeedback.delayed(onPressed),
      icon: Icon(icon),
      iconSize: 25,
      constraints: const BoxConstraints.tightFor(width: 50, height: 50),
    ),
  );
  Widget _fundChip(String label, String value, IconData icon) => PressScale(
    child: ChoiceChip(
      avatar: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      selected: _sourceFund == value,
      onSelected: ButtonFeedback.delayedValue(
        (_) => setState(() => _sourceFund = value),
      ),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
    ),
  );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<ShopRepository>().stockIn(
        productId: widget.product.id!,
        quantity: _quantity,
        reason: 'Stok masuk',
        costPrice: _cost.text.trim().isEmpty ? null : _unitCost,
        sourceFund: _sourceFund,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Gagal mencatat stok')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
