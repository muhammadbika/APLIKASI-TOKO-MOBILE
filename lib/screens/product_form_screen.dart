import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/image_utils.dart';
import '../core/rupiah_formatter.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/skeleton_loading.dart';
import '../widgets/product_image.dart';
import 'barcode_scanner_screen.dart';

import '../widgets/button_micro_interaction.dart';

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
  String? _imageBase64;
  bool _saving = false;
  bool _processingPhoto = false;
  bool _barcodeEnabled = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _price = TextEditingController(
      text: product == null ? '' : formatRupiahInput(product.price),
    );
    _cost = TextEditingController(
      text: product?.costPrice == null
          ? ''
          : formatRupiahInput(product!.costPrice!),
    );
    _minStock = TextEditingController(
      text: (product?.minStock ?? 5).toString(),
    );
    _barcode = TextEditingController(text: product?.barcode ?? '');
    _category = product?.category ?? 'Umum';
    _unit = product?.unit ?? 'pcs';
    _imageBase64 = product?.imageBase64;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recoverPickedPhoto();
      _loadDefaultMinStock();
    });
  }

  Future<void> _loadDefaultMinStock() async {
    try {
      final settings = await context.read<ShopRepository>().getSettings();
      if (!mounted) return;
      setState(() {
        if (widget.product == null && _minStock.text == '5') {
          _minStock.text = settings.defaultMinStock.toString();
        }
        _barcodeEnabled = settings.barcodeEnabled;
      });
    } catch (_) {
      // Keep the schema default when settings are unavailable offline.
    }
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
            Row(
              children: [
                Expanded(
                  child: _field(
                    _barcode,
                    'Barcode · opsional',
                    icon: Icons.qr_code_2_rounded,
                  ),
                ),
                if (_barcodeEnabled) ...[
                  const SizedBox(width: 8),
                  PressScale(
                    child: IconButton.outlined(
                      tooltip: 'Pindai barcode',
                      onPressed: ButtonFeedback.delayed(_scanBarcode),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: AppColors.forest,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            PressScale(
              child: FilledButton.icon(
                onPressed: ButtonFeedback.delayed(_saving ? null : _save),
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
            if (widget.product != null) ...[
              const SizedBox(height: 10),
              PressScale(
                child: OutlinedButton.icon(
                  onPressed: ButtonFeedback.delayed(
                    _saving ? null : _toggleArchive,
                  ),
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
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _photoPicker() => PressScale(
    child: InkWell(
      onTap: ButtonFeedback.delayed(_processingPhoto ? null : _choosePhoto),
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
        child: _processingPhoto
            ? const Center(
                child: SkeletonLoadingBlock(
                  width: 148,
                  height: 132,
                  label: '',
                  radius: 24,
                  photo: true,
                ),
              )
            : (_imageBase64 != null && _imageBase64!.isNotEmpty) ||
                  (widget.product?.imageAssetPath?.isNotEmpty ?? false)
            ? ProductImage(
                imageBase64: _imageBase64,
                imageAssetPath: widget.product?.imageAssetPath,
                category: _category,
                width: 148,
                height: 132,
                iconSize: 36,
                borderRadius: BorderRadius.circular(24),
              )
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
    ),
  );

  Future<void> _choosePhoto() async {
    try {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Wrap(
            children: [
              PressScale(
                child: ListTile(
                  minLeadingWidth: 48,
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Galeri'),
                  onTap: ButtonFeedback.delayed(
                    () => Navigator.pop(context, ImageSource.gallery),
                  ),
                ),
              ),
              PressScale(
                child: ListTile(
                  minLeadingWidth: 48,
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Kamera'),
                  onTap: ButtonFeedback.delayed(
                    () => Navigator.pop(context, ImageSource.camera),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (source == null) return;
      final selected = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 960,
        maxHeight: 960,
      );
      if (selected == null) return;
      await _storePhoto(selected);
    } catch (_) {
      _showPhotoError();
    }
  }

  Future<void> _recoverPickedPhoto() async {
    try {
      final result = await ImagePicker().retrieveLostData();
      final files = result.files;
      if (files != null && files.isNotEmpty) {
        await _storePhoto(files.first);
      }
    } catch (_) {
      // The form remains usable if the picker has no recoverable image.
    }
  }

  Future<void> _storePhoto(XFile source) async {
    if (mounted) setState(() => _processingPhoto = true);
    try {
      final bytes = await source.readAsBytes();
      if (bytes.isEmpty) throw const FormatException('Foto kosong.');
      final compressed = await compressImageBytesToBase64InBackground(bytes);
      if (mounted) setState(() => _imageBase64 = compressed);
    } catch (_) {
      _showPhotoError();
    } finally {
      if (mounted) setState(() => _processingPhoto = false);
    }
  }

  void _showPhotoError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Foto gagal diproses. Coba pilih JPG atau PNG.'),
        backgroundColor: AppColors.red,
      ),
    );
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
          price: parseRupiahToInt(_price.text),
          costPrice: _cost.text.trim().isEmpty
              ? null
              : parseRupiahToInt(_cost.text),
          stock: old?.stock ?? 0,
          minStock: _int(_minStock.text),
          imageBase64: _imageBase64,
          imageAssetPath: old?.imageAssetPath,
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

  Future<void> _scanBarcode() async {
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (barcode == null || !mounted) return;
    await HapticFeedback.lightImpact();
    setState(() => _barcode.text = barcode);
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
    inputFormatters: number
        ? (prefix == 'Rp'
              ? [const RupiahInputFormatter()]
              : [FilteringTextInputFormatter.digitsOnly])
        : null,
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
  int _int(String value) => parseRupiahToInt(value);
}
