import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/app_lottie.dart';
import '../widgets/skeleton_loading.dart';
import '../widgets/product_image.dart';
import 'product_form_screen.dart';
import 'stock_correction_screen.dart';
import 'stock_in_screen.dart';

import '../widgets/button_micro_interaction.dart';

enum _InventoryFilter { active, low, archived }

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _search = TextEditingController();
  _InventoryFilter _filter = _InventoryFilter.active;
  late Future<List<Product>> _products;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _products = context.read<ShopRepository>().getProducts(
      includeArchived: true,
    );
  }

  void _reload() => setState(() {
    _products = context.read<ShopRepository>().getProducts(
      includeArchived: true,
    );
  });

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Barang'),
        actions: [
          PressScale(
            child: IconButton(
              tooltip: 'Koreksi stok',
              icon: const Icon(Icons.fact_check_outlined),
              onPressed: ButtonFeedback.delayed(() async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StockCorrectionScreen(),
                  ),
                );
                _reload();
              }),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: PressScale(
        child: FloatingActionButton.extended(
          onPressed: ButtonFeedback.delayed(() async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProductFormScreen()),
            );
            _reload();
          }),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Barang'),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              narrow ? 14 : 20,
              0,
              narrow ? 14 : 20,
              10,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari barang',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : PressScale(
                            child: IconButton(
                              icon: const Icon(Icons.close),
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
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _filterChip('Aktif', _InventoryFilter.active),
                        const SizedBox(width: 8),
                        _filterChip('Menipis', _InventoryFilter.low),
                        const SizedBox(width: 8),
                        _filterChip('Arsip', _InventoryFilter.archived),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Product>>(
              future: _products,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SkeletonLoadingList(
                    itemCount: 6,
                    itemHeight: 78,
                    leadingSize: 62,
                    trailingWidth: 54,
                    trailingHeight: 20,
                    trailingSecondary: true,
                    gap: 8,
                    scrollable: true,
                  );
                }
                if (snapshot.hasError) {
                  return const Center(child: Text('Gagal memuat barang'));
                }
                final query = _search.text.trim().toLowerCase();
                final products = (snapshot.data ?? []).where((p) {
                  final inFilter = switch (_filter) {
                    _InventoryFilter.active => !p.isArchived,
                    _InventoryFilter.low =>
                      !p.isArchived && p.stock <= p.minStock,
                    _InventoryFilter.archived => p.isArchived,
                  };
                  return inFilter &&
                      (query.isEmpty ||
                          p.name.toLowerCase().contains(query) ||
                          (p.barcode ?? '').contains(query));
                }).toList();
                if (products.isEmpty) {
                  final stockIsSafe =
                      _filter == _InventoryFilter.low && query.isEmpty;
                  final archiveIsEmpty =
                      _filter == _InventoryFilter.archived && query.isEmpty;
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppLottie(
                          asset: stockIsSafe
                              ? 'assets/lottie/stock_safe.json'
                              : archiveIsEmpty
                              ? 'assets/lottie/archive_empty.json'
                              : 'assets/lottie/empty.json',
                          fallbackIcon: Icons.inventory_2_outlined,
                          fallbackColor: AppColors.forest,
                          size: stockIsSafe || archiveIsEmpty ? 120 : 56,
                          repeat: stockIsSafe || archiveIsEmpty,
                        ),
                        SizedBox(
                          height: stockIsSafe || archiveIsEmpty ? 12 : 8,
                        ),
                        Text(
                          stockIsSafe
                              ? 'Stok Barang Masih Aman'
                              : _filter == _InventoryFilter.archived
                              ? 'Belum ada barang yang diarsipkan'
                              : 'Barang belum ada',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (_filter == _InventoryFilter.active &&
                            (snapshot.data ?? []).isEmpty) ...[
                          const SizedBox(height: 12),
                          PressScale(
                            child: OutlinedButton.icon(
                              onPressed: ButtonFeedback.delayed(
                                () => _loadCatalog(),
                              ),
                              icon: const Icon(Icons.auto_awesome_outlined),
                              label: const Text('Muat Katalog Contoh'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    narrow ? 14 : 20,
                    2,
                    narrow ? 14 : 20,
                    112,
                  ),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _ProductCard(
                    product: products[index],
                    onChanged: _reload,
                    onEdit: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProductFormScreen(product: products[index]),
                        ),
                      );
                      _reload();
                    },
                    onStock: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              StockInScreen(product: products[index]),
                        ),
                      );
                      _reload();
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadCatalog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Muat katalog contoh?'),
        content: const Text(
          'Barang contoh yang namanya belum ada akan ditambahkan. Harga dan stok bisa diedit.',
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Batal'),
            ),
          ),
          PressScale(
            child: FilledButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Muat'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final count = await context
          .read<ShopRepository>()
          .addMissingDefaultCatalogItems();
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? 'Katalog sudah lengkap'
                  : '$count barang ditambahkan',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Gagal memuat katalog')));
      }
    }
  }

  Widget _filterChip(String label, _InventoryFilter filter) => PressScale(
    child: ChoiceChip(
      label: Text(label),
      selected: _filter == filter,
      onSelected: ButtonFeedback.delayedValue(
        (_) => setState(() => _filter = filter),
      ),
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onChanged,
    required this.onEdit,
    required this.onStock,
  });
  final Product product;
  final VoidCallback onChanged, onEdit, onStock;

  @override
  Widget build(BuildContext context) {
    final depleted = product.stock <= 0;
    final low = !depleted && product.stock <= product.minStock;
    final color = depleted
        ? AppColors.red
        : low
        ? AppColors.orange
        : AppColors.forest;
    return Material(
      color: AppColors.white,
      elevation: 2,
      shadowColor: const Color(0x33012D1D),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: PressScale(
        child: InkWell(
          onTap: ButtonFeedback.delayed(onEdit),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                ProductImage(
                  imageBase64: product.imageBase64,
                  imageAssetPath: product.imageAssetPath,
                  category: product.category,
                  width: 62,
                  height: 62,
                  iconSize: 27,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              product.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.deepForest,
                                fontSize: 14,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          PressScale(
                            child: IconButton(
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 40,
                                height: 40,
                              ),
                              tooltip: 'Info',
                              onPressed: ButtonFeedback.delayed(
                                () => showModalBottomSheet<void>(
                                  context: context,
                                  showDragHandle: true,
                                  builder: (_) =>
                                      _ProductInfo(product: product),
                                ),
                              ),
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                size: 21,
                              ),
                            ),
                          ),
                        ],
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(product.price),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepForest,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      constraints: const BoxConstraints(minWidth: 54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: depleted
                            ? AppColors.red
                            : color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          depleted
                              ? 'Habis'
                              : '${product.stock} ${product.unit}',
                          style: TextStyle(
                            color: depleted ? AppColors.white : color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    if (!product.isArchived)
                      PressScale(
                        child: IconButton(
                          tooltip: 'Stok masuk',
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          onPressed: ButtonFeedback.delayed(onStock),
                          icon: const Icon(Icons.add_box_outlined, size: 21),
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

class _ProductInfo extends StatelessWidget {
  const _ProductInfo({required this.product});
  final Product product;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductImage(
            imageBase64: product.imageBase64,
            imageAssetPath: product.imageAssetPath,
            category: product.category,
            width: 82,
            height: 82,
            iconSize: 27,
            borderRadius: BorderRadius.circular(15),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text('${product.category} · ${product.unit}'),
                Text(
                  'Modal ${product.costPrice == null ? '—' : formatRupiah(product.costPrice!)}',
                ),
                Text('Batas tipis ${product.minStock} ${product.unit}'),
                if (product.barcode?.isNotEmpty == true)
                  Text('Barcode ${product.barcode}'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
