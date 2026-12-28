import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';

import '../widgets/button_micro_interaction.dart';

class StockCorrectionScreen extends StatefulWidget {
  const StockCorrectionScreen({super.key});
  @override
  State<StockCorrectionScreen> createState() => _StockCorrectionScreenState();
}

class _StockCorrectionScreenState extends State<StockCorrectionScreen> {
  final _form = GlobalKey<FormState>();
  final _physical = TextEditingController();
  final _reasons = const [
    'Selisih hitung',
    'Rusak/bocor',
    'Kedaluwarsa',
    'Hilang',
  ];
  Product? _product;
  String? _reason;
  bool _saving = false;

  @override
  void dispose() {
    _physical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Koreksi stok')),
    body: FutureBuilder<List<Product>>(
      future: context.read<ShopRepository>().getProducts(),
      builder: (context, snapshot) {
        final products = snapshot.data ?? const <Product>[];
        return Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.deepForest,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      color: AppColors.white,
                      size: 30,
                    ),
                    SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        'Hitung fisik\nSesuaikan stok',
                        style: TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<Product>(
                initialValue: _product,
                isExpanded: true,
                decoration: _decoration(
                  'Pilih barang',
                  Icons.inventory_2_outlined,
                ),
                items: [
                  for (final p in products)
                    DropdownMenuItem(
                      value: p,
                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (p) {
                  setState(() {
                    _product = p;
                    _physical.text = p?.stock.toString() ?? '';
                  });
                },
              ),
              if (_product != null)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Text(
                    'Stok sistem: ${_product!.stock} ${_product!.unit}',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _physical,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) => _product == null
                    ? 'Pilih barang'
                    : v == null || v.isEmpty
                    ? 'Wajib diisi'
                    : null,
                decoration: _decoration('Stok fisik', Icons.numbers_rounded),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: _reason,
                decoration: _decoration('Alasan wajib', Icons.rule_rounded),
                items: [
                  for (final reason in _reasons)
                    DropdownMenuItem(value: reason, child: Text(reason)),
                ],
                onChanged: (v) => setState(() => _reason = v),
                validator: (v) => v == null ? 'Pilih alasan' : null,
              ),
              const SizedBox(height: 24),
              PressScale(
                child: FilledButton.icon(
                  onPressed: ButtonFeedback.delayed(_saving ? null : _save),
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(_saving ? 'Menyimpan…' : 'Simpan koreksi'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  'Koreksi tidak mengubah saldo kas',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon),
    filled: true,
    fillColor: AppColors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  );

  Future<void> _save() async {
    if (!_form.currentState!.validate() ||
        _product == null ||
        _reason == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<ShopRepository>().correctStock(
        productId: _product!.id!,
        physicalStock: int.parse(_physical.text),
        reason: _reason!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan koreksi')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
