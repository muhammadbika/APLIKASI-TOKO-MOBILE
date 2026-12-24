import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import 'product_form_screen.dart';
import 'stock_correction_screen.dart';
import 'stock_in_screen.dart';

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
          IconButton(
            tooltip: 'Koreksi stok',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const StockCorrectionScreen(),
                ),
              );
              _reload();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProductFormScreen()),
          );
          _reload();
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('+ Barang'),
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
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                    filled: true,
                    fillColor: AppColors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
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
                  return const Center(child: CircularProgressIndicator());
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
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 48,
                          color: AppColors.forest.withValues(alpha: .45),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _filter == _InventoryFilter.archived
                              ? 'Belum ada arsip'
                              : 'Barang belum ada',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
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
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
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

  Widget _filterChip(String label, _InventoryFilter filter) => ChoiceChip(
    label: Text(label),
    selected: _filter == filter,
    onSelected: (_) => setState(() => _filter = filter),
    visualDensity: VisualDensity.compact,
    showCheckmark: false,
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
    final label = depleted
        ? 'Habis'
        : low
        ? 'Tipis'
        : 'Aman';
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: [
              _ProductThumb(path: product.imagePath, size: 70),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          tooltip: 'Info',
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            showDragHandle: true,
                            builder: (_) => _ProductInfo(product: product),
                          ),
                          icon: const Icon(
                            Icons.info_outline_rounded,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      formatRupiah(product.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.deepForest,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '$label · ${product.stock}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                        if (product.isArchived)
                          const Text(
                            'Arsip',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        if (!product.isArchived)
                          SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: onStock,
                              icon: const Icon(Icons.add, size: 17),
                              label: const Text('Stok'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                ),
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.path, required this.size});
  final String? path;
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: SizedBox(
      width: size,
      height: size,
      child: path != null && File(path!).existsSync()
          ? Image.file(
              File(path!),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _placeholder(),
            )
          : _placeholder(),
    ),
  );
  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFF1EEE7),
    child: const Icon(Icons.image_outlined, color: AppColors.forest, size: 27),
  );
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
          _ProductThumb(path: product.imagePath, size: 82),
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
