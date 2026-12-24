import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({this.product, super.key});
  final Product? product;
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _price, _cost, _minStock, _barcode;
  late String _category, _unit;
  String? _imagePath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _price = TextEditingController(
      text: product == null ? '' : product.price.toString(),
    );
    _cost = TextEditingController(text: product?.costPrice?.toString() ?? '');
    _minStock = TextEditingController(
      text: (product?.minStock ?? 5).toString(),
    );
    _barcode = TextEditingController(text: product?.barcode ?? '');
    _category = product?.category ?? 'Umum';
    _unit = product?.unit ?? 'pcs';
    _imagePath = product?.imagePath;
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverPickedPhoto());
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _cost.dispose();
    _minStock.dispose();
    _barcode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.product == null ? 'Barang baru' : 'Edit barang'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            narrow ? 16 : 22,
            12,
            narrow ? 16 : 22,
            30,
          ),
          children: [
            Center(child: _photoPicker()),
            const SizedBox(height: 20),
            _field(
              _name,
              'Nama barang',
              icon: Icons.inventory_2_outlined,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Nama wajib' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dropdown('Kategori', _category, const [
                    'Umum',
                    'Makanan',
                    'Minuman',
                    'Sembako',
                    'Perawatan',
                    'Lainnya',
                  ], (v) => setState(() => _category = v!)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _dropdown('Satuan', _unit, const [
                    'pcs',
                    'pack',
                    'botol',
                    'bungkus',
                    'kg',
                    'liter',
                  ], (v) => setState(() => _unit = v!)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _field(
              _price,
              'Harga jual',
              icon: Icons.sell_outlined,
              number: true,
              prefix: 'Rp',
              validator: _requiredNumber,
            ),
            const SizedBox(height: 12),
            _field(
              _cost,
              'Harga modal · opsional',
              icon: Icons.payments_outlined,
              number: true,
              prefix: 'Rp',
            ),
            const SizedBox(height: 12),
            _field(
              _minStock,
              'Batas stok tipis',
              icon: Icons.notifications_active_outlined,
              number: true,
              validator: _requiredNumber,
            ),
            const SizedBox(height: 12),
            _field(
              _barcode,
              'Barcode · opsional',
              icon: Icons.qr_code_2_rounded,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            if (widget.product != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : _toggleArchive,
                icon: Icon(
                  widget.product!.isArchived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                ),
                label: Text(
                  widget.product!.isArchived
                      ? 'Pulihkan barang'
                      : 'Arsipkan barang',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: AppColors.forest,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _photoPicker() => InkWell(
    onTap: _choosePhoto,
    borderRadius: BorderRadius.circular(24),
    child: Container(
      width: 148,
      height: 132,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.forest.withValues(alpha: .12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: _imagePath != null && File(_imagePath!).existsSync()
          ? Image.file(File(_imagePath!), fit: BoxFit.cover)
          : const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 33,
                  color: AppColors.forest,
                ),
                SizedBox(height: 8),
                Text(
                  'Foto barang',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Galeri / Kamera',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
    ),
  );

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              minLeadingWidth: 48,
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              minLeadingWidth: 48,
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final selected = await ImagePicker().pickImage(
      source: source,
      imageQuality: 82,
      maxWidth: 1500,
    );
    if (selected == null) return;
    await _storePhoto(selected.path);
  }

  Future<void> _recoverPickedPhoto() async {
    try {
      final result = await ImagePicker().retrieveLostData();
      final files = result.files;
      if (files != null && files.isNotEmpty) {
        await _storePhoto(files.first.path);
      }
    } catch (_) {
      // The form remains usable if the picker has no recoverable image.
    }
  }

  Future<void> _storePhoto(String sourcePath) async {
    final directory = await getApplicationDocumentsDirectory();
    final photoDirectory = Directory(p.join(directory.path, 'product_photos'));
    await photoDirectory.create(recursive: true);
    final extension = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    final stored = await File(sourcePath).copy(
      p.join(
        photoDirectory.path,
        '${DateTime.now().microsecondsSinceEpoch}$extension',
      ),
    );
    if (mounted) setState(() => _imagePath = stored.path);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final old = widget.product;
      await context.read<ShopRepository>().saveProduct(
        Product(
          id: old?.id,
          name: _name.text.trim(),
          sku: old?.sku,
          barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
          category: _category,
          unit: _unit,
          price: _int(_price.text),
          costPrice: _cost.text.trim().isEmpty ? null : _int(_cost.text),
          stock: old?.stock ?? 0,
          minStock: _int(_minStock.text),
          imagePath: _imagePath,
          isArchived: old?.isArchived ?? false,
          createdAt: old?.createdAt,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Gagal menyimpan barang')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleArchive() async {
    final product = widget.product!;
    await context.read<ShopRepository>().setArchived(
      product.id!,
      !product.isArchived,
    );
    if (mounted) Navigator.pop(context, true);
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    IconData? icon,
    bool number = false,
    String? prefix,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      prefixText: prefix == null ? null : '$prefix ',
      prefixIcon: icon == null ? null : Icon(icon),
      filled: true,
      fillColor: AppColors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      errorMaxLines: 2,
    ),
  );

  Widget _dropdown(
    String label,
    String value,
    List<String> values,
    ValueChanged<String?> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: values.contains(value) ? value : values.first,
    onChanged: changed,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    items: [
      for (final item in values)
        DropdownMenuItem(
          value: item,
          child: Text(item, overflow: TextOverflow.ellipsis),
        ),
    ],
  );

  String? _requiredNumber(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi' : null;
  int _int(String value) =>
      int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}
