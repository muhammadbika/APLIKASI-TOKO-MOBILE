import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/app_lottie.dart';
import '../widgets/skeleton_loading.dart';
import 'barcode_scanner_screen.dart';
import '../widgets/product_image.dart';
import 'payment_sheet.dart';
import 'receipt_screen.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

const _defaultCategories = <String>['Semua', 'Sembako', 'Minuman', 'Jajanan'];

class CashierScreen extends StatefulWidget {
  const CashierScreen({
    this.refreshToken = 0,
    this.startWithBarcodeScanner = false,
    super.key,
  });

  final int refreshToken;
  final bool startWithBarcodeScanner;

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  final _search = TextEditingController();
  final Map<String, CartLine> _cartByProductId = <String, CartLine>{};
  final Set<String> _approvedNegativeStockIds = <String>{};

  List<Product> _products = const [];
  AppSettings _settings = const AppSettings();
  List<CartLine> _pendingDraft = const [];
  bool _draftChecked = false;
  bool _loading = true;
  String? _loadError;
  String _selectedCategory = 'Semua';
  Future<void> _draftSaveQueue = Future<void>.value();
  bool _initialScannerStarted = false;

  ShopRepository get _repo => context.read<ShopRepository>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _loadData(checkDraft: true),
    );
  }

  @override
  void didUpdateWidget(covariant CashierScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadData(checkDraft: false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadData({required bool checkDraft}) async {
    if (!mounted) return;
    setState(() {
      if (_products.isEmpty && _loadError == null) _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait<Object>([
        _repo.getProducts(),
        _repo.getSettings(),
        if (checkDraft && !_draftChecked) _repo.readCartDraft(),
      ]);
      if (!mounted) return;
      final products = results[0] as List<Product>;
      final settings = results[1] as AppSettings;
      final draft = checkDraft && !_draftChecked
          ? (results[2] as List<CartLine>)
          : _pendingDraft;
      setState(() {
        _products = products;
        _settings = settings;
        if (checkDraft && !_draftChecked) {
          _draftChecked = true;
          _pendingDraft = draft;
        }
        _loading = false;
      });
      if (widget.startWithBarcodeScanner && !_initialScannerStarted) {
        _initialScannerStarted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_scanBarcode());
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Gagal memuat kasir';
      });
    }
  }

  List<String> get _categories {
    final result = <String>[..._defaultCategories];
    final seen = result.map((c) => c.toLowerCase()).toSet();
    for (final product in _products) {
      final category = product.category.trim();
      if (category.isNotEmpty && seen.add(category.toLowerCase())) {
        result.add(category);
      }
    }
    return result;
  }

  List<Product> get _filteredProducts {
    final query = _search.text.trim().toLowerCase();
    return _products.where((product) {
      final matchCategory =
          _selectedCategory == 'Semua' ||
          product.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchQuery =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          (product.barcode?.toLowerCase().contains(query) ?? false);
      return matchCategory && matchQuery;
    }).toList();
  }

  List<CartLine> get _cartItems => _cartByProductId.values.toList();

  int get _cartItemCount => _cartByProductId.length;

  int get _cartTotalPcs =>
      _cartByProductId.values.fold<int>(0, (sum, line) => sum + line.quantity);

  int get _cartTotalAmount =>
      _cartByProductId.values.fold<int>(0, (sum, line) => sum + line.subtotal);

  bool get _cartExceedsStock {
    final byId = {
      for (final p in _products)
        if (p.id != null) p.id!: p,
    };
    for (final line in _cartByProductId.values) {
      final product = line.productId == null ? null : byId[line.productId];
      if (product != null && line.quantity > product.stock) {
        return true;
      }
    }
    return false;
  }

  void _enqueueDraftSave(List<CartLine> snapshot) {
    _draftSaveQueue = _draftSaveQueue.catchError((_) {}).then((_) async {
      try {
        if (snapshot.isEmpty) {
          await _repo.clearCartDraft();
        } else {
          await _repo.saveCartDraft(snapshot);
        }
      } catch (_) {
        // Keep in-memory cart usable even if persistence hits a transient error.
      }
    });
  }

  Future<void> _restoreDraft() async {
    final draft = _pendingDraft;
    setState(() {
      _cartByProductId.clear();
      _approvedNegativeStockIds.clear();
      for (final line in draft) {
        if (line.productId != null) {
          _cartByProductId[line.productId!] = line;
        }
      }
      _pendingDraft = const [];
    });
  }

  Future<void> _discardDraft() async {
    setState(() => _pendingDraft = const []);
    _enqueueDraftSave(const []);
  }

  Future<void> _addToCart(Product product) async {
    final productId = product.id;
    if (productId == null) return;
    final currentQty = _cartByProductId[productId]?.quantity ?? 0;
    final nextQty = currentQty + 1;

    if (nextQty > product.stock) {
      if (!_settings.asksOnZeroStock) {
        _showToast(
          product.stock <= 0 ? 'Stok habis' : 'Stok tersisa ${product.stock}',
          isError: true,
        );
        return;
      }
      if (!_approvedNegativeStockIds.contains(productId)) {
        final confirmed = await _confirmNegativeStock(product);
        if (!confirmed || !mounted) return;
        _approvedNegativeStockIds.add(productId);
      }
    }

    await HapticFeedback.lightImpact();
    setState(() {
      _pendingDraft = const [];
      _cartByProductId[productId] = CartLine(
        productId: productId,
        productName: product.name,
        quantity: nextQty,
        unitPrice: product.price,
        unitCost: product.costPrice ?? 0,
        costPriceMissing: product.costPrice == null,
      );
    });
    _enqueueDraftSave(_cartItems);
  }

  void _decrementFromCart(Product product) {
    final productId = product.id;
    if (productId == null) return;
    final current = _cartByProductId[productId];
    if (current == null) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (current.quantity <= 1) {
        _cartByProductId.remove(productId);
        _approvedNegativeStockIds.remove(productId);
      } else {
        final nextQty = current.quantity - 1;
        _cartByProductId[productId] = CartLine(
          productId: productId,
          productName: current.productName,
          quantity: nextQty,
          unitPrice: current.unitPrice,
          unitCost: current.unitCost,
          costPriceMissing: current.costPriceMissing,
        );
        if (nextQty <= product.stock) {
          _approvedNegativeStockIds.remove(productId);
        }
      }
    });
    _enqueueDraftSave(_cartItems);
  }

  Future<void> _scanBarcode() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            BarcodeScannerScreen(onBarcodeDetected: _addScannedBarcode),
      ),
    );
  }

  Future<bool> _addScannedBarcode(String barcode) async {
    final product = _products.cast<Product?>().firstWhere(
      (item) => item?.barcode?.trim() == barcode.trim(),
      orElse: () => null,
    );
    if (product == null) return false;

    final productId = product.id;
    if (productId == null) return false;
    final quantityBefore = _cartByProductId[productId]?.quantity ?? 0;
    await _addToCart(product);
    final quantityAfter = _cartByProductId[productId]?.quantity ?? 0;
    return quantityAfter > quantityBefore;
  }

  Future<bool> _confirmNegativeStock(Product product) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stok kurang'),
        content: Text('${product.name} sisa ${product.stock}. Tetap jual?'),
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
              child: const Text('Tetap jual'),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _openPayment() async {
    if (_cartItems.isEmpty) return;
    final exceedsStock = _cartExceedsStock;
    if (exceedsStock && !_settings.asksOnZeroStock) {
      _showToast('Stok tidak cukup', isError: true);
      return;
    }

    final imageBase64Map = <String, String?>{
      for (final p in _products)
        if (p.id != null) p.id!: p.imageBase64,
    };
    final imageAssetPathMap = <String, String?>{
      for (final p in _products)
        if (p.id != null) p.id!: p.imageAssetPath,
    };
    final categoryMap = <String, String>{
      for (final p in _products)
        if (p.id != null) p.id!: p.category,
    };

    final result = await showModalBottomSheet<CheckoutResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PaymentSheet(
        items: _cartItems,
        imageBase64ByProductId: imageBase64Map,
        imageAssetPathByProductId: imageAssetPathMap,
        categoryByProductId: categoryMap,
        allowNegativeStock: exceedsStock && _settings.asksOnZeroStock,
      ),
    );

    if (result == null || !mounted) return;
    setState(() {
      _cartByProductId.clear();
      _approvedNegativeStockIds.clear();
      _pendingDraft = const [];
    });
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ReceiptScreen(result: result)),
    );
    if (mounted) await _loadData(checkDraft: false);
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
    final horizontalPad = narrow ? 12.0 : 16.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardExtent = 236.0 + ((textScale - 1.0).clamp(0.0, 0.8) * 60.0);
    final products = _filteredProducts;
    final hasCart = _cartByProductId.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Kasir')),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  0,
                  horizontalPad,
                  8,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Cari barang',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : PressScale(
                                      child: IconButton(
                                        tooltip: 'Hapus',
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 48,
                                              height: 48,
                                            ),
                                        icon: const Icon(Icons.close_rounded),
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
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        if (_settings.barcodeEnabled) ...[
                          const SizedBox(width: 8),
                          Material(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(16),
                            child: PressScale(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: ButtonFeedback.delayed(_scanBarcode),
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: const Icon(
                                    Icons.qr_code_scanner_rounded,
                                    color: AppColors.forest,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final category = _categories[index];
                          final selected = category == _selectedCategory;
                          return PressScale(
                            child: ChoiceChip(
                              label: Text(category),
                              selected: selected,
                              showCheckmark: false,
                              selectedColor: AppColors.forest,
                              backgroundColor: AppColors.white,
                              side: BorderSide(
                                color: selected
                                    ? AppColors.forest
                                    : AppColors.border,
                              ),
                              labelStyle: TextStyle(
                                color: selected
                                    ? AppColors.white
                                    : AppColors.forest,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              onSelected: ButtonFeedback.delayedValue(
                                (_) => setState(
                                  () => _selectedCategory = category,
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
              if (_pendingDraft.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    0,
                    horizontalPad,
                    10,
                  ),
                  child: _DraftBanner(
                    draft: _pendingDraft,
                    onContinue: _restoreDraft,
                    onDiscard: _discardDraft,
                  ),
                ),
              Expanded(
                child: _buildBody(
                  products: products,
                  horizontalPad: horizontalPad,
                  cardExtent: cardExtent,
                  hasCart: hasCart,
                ),
              ),
            ],
          ),
          Positioned(
            left: horizontalPad,
            right: horizontalPad,
            bottom: 10,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.35),
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: !hasCart
                  ? const SizedBox.shrink(key: ValueKey('empty-cart'))
                  : _loading
                  ? const SkeletonCashierCartBar(key: ValueKey('loading-cart'))
                  : _FloatingCartBar(
                      key: const ValueKey('cashier-cart-bar'),
                      itemCount: _cartItemCount,
                      totalPcs: _cartTotalPcs,
                      totalAmount: _cartTotalAmount,
                      onPay: _openPayment,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required List<Product> products,
    required double horizontalPad,
    required double cardExtent,
    required bool hasCart,
  }) {
    if (_loading) {
      return SkeletonCashierGrid(
        itemHeight: cardExtent,
        horizontalPadding: horizontalPad,
        hasCart: hasCart,
      );
    }
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.red,
              size: 42,
            ),
            const SizedBox(height: 8),
            Text(_loadError!, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            PressScale(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 48),
                ),
                onPressed: ButtonFeedback.delayed(
                  () => _loadData(checkDraft: !_draftChecked),
                ),
                child: const Text('Coba lagi'),
              ),
            ),
          ],
        ),
      );
    }
    if (products.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLottie(
              asset: 'assets/lottie/empty.json',
              fallbackIcon: Icons.point_of_sale_outlined,
              fallbackColor: AppColors.forest,
              size: 56,
              repeat: false,
            ),
            const SizedBox(height: 8),
            Text(
              _products.isEmpty ? 'Barang belum ada' : 'Tidak ditemukan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        2,
        horizontalPad,
        hasCart ? 104 : 24,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: cardExtent,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        final qty = product.id == null
            ? 0
            : (_cartByProductId[product.id!]?.quantity ?? 0);
        return _CashierProductCard(
          product: product,
          qty: qty,
          onAdd: () => _addToCart(product),
          onRemove: () => _decrementFromCart(product),
        );
      },
    );
  }
}

class _DraftBanner extends StatelessWidget {
  const _DraftBanner({
    required this.draft,
    required this.onContinue,
    required this.onDiscard,
  });

  final List<CartLine> draft;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final totalPcs = draft.fold<int>(0, (sum, line) => sum + line.quantity);
    final totalAmount = draft.fold<int>(0, (sum, line) => sum + line.subtotal);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shopping_cart_checkout_rounded,
                color: AppColors.orange,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Lanjutkan keranjang?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.deepForest,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$totalPcs pcs · ${formatRupiah(totalAmount)}',
                        maxLines: 1,
                        style: const TextStyle(
                          color: AppColors.forest,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PressScale(
                  child: OutlinedButton(
                    onPressed: ButtonFeedback.delayed(onDiscard),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: AppColors.red,
                      backgroundColor: AppColors.white,
                      side: BorderSide(
                        color: AppColors.red.withValues(alpha: 0.35),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Hapus'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PressScale(
                  child: FilledButton(
                    onPressed: ButtonFeedback.delayed(onContinue),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: AppColors.forest,
                      foregroundColor: AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Lanjutkan'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CashierProductCard extends StatelessWidget {
  const _CashierProductCard({
    required this.product,
    required this.qty,
    required this.onAdd,
    required this.onRemove,
  });

  final Product product;
  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final depleted = product.stock <= 0;
    final low = !depleted && product.stock <= product.minStock;
    final badgeBg = depleted
        ? AppColors.red
        : low
        ? AppColors.orange
        : AppColors.white.withValues(alpha: 0.94);
    final badgeFg = (depleted || low) ? AppColors.white : AppColors.forest;
    final badgeLabel = depleted
        ? 'Habis'
        : low
        ? 'Tipis · ${product.stock}'
        : '${product.stock} ${product.unit}';

    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 3,
      shadowColor: const Color(0x33012D1D),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: qty > 0 ? AppColors.forest : AppColors.border,
            width: qty > 0 ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PressScale(
                child: InkWell(
                  onTap: ButtonFeedback.delayed(onAdd),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        children: [
                          ProductImage(
                            imageBase64: product.imageBase64,
                            imageAssetPath: product.imageAssetPath,
                            category: product.category,
                            width: double.infinity,
                            height: 112,
                            iconSize: 36,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(11),
                            ),
                          ),
                          Positioned(
                            left: 7,
                            top: 7,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(12),
                                border: (depleted || low)
                                    ? null
                                    : Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                badgeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: badgeFg,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: _tabular,
                                ),
                              ),
                            ),
                          ),
                          if (qty > 0)
                            Positioned(
                              right: 7,
                              top: 7,
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 26),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.orange,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  '${qty}x',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: _tabular,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(9, 7, 9, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.deepForest,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatRupiah(product.price),
                                style: const TextStyle(
                                  color: AppColors.forest,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  height: 1.2,
                                  fontFeatures: _tabular,
                                ),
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
            if (qty == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: SizedBox(
                  height: 48,
                  child: PressScale(
                    child: FilledButton.tonalIcon(
                      onPressed: ButtonFeedback.delayed(onAdd),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Pilih'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: depleted
                            ? AppColors.red.withValues(alpha: 0.08)
                            : AppColors.forest.withValues(alpha: 0.1),
                        foregroundColor: depleted
                            ? AppColors.red
                            : AppColors.forest,
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                margin: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                decoration: BoxDecoration(
                  color: AppColors.forest.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PressScale(
                      child: IconButton(
                        tooltip: 'Kurangi',
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: ButtonFeedback.delayed(onRemove),
                        icon: const Icon(
                          Icons.remove_rounded,
                          color: AppColors.forest,
                        ),
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$qty',
                          style: const TextStyle(
                            color: AppColors.deepForest,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            fontFeatures: _tabular,
                          ),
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
                        padding: EdgeInsets.zero,
                        onPressed: ButtonFeedback.delayed(onAdd),
                        icon: const Icon(
                          Icons.add_rounded,
                          color: AppColors.forest,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FloatingCartBar extends StatelessWidget {
  const _FloatingCartBar({
    required this.itemCount,
    required this.totalPcs,
    required this.totalAmount,
    required this.onPay,
    super.key,
  });

  final int itemCount;
  final int totalPcs;
  final int totalAmount;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
    decoration: BoxDecoration(
      color: AppColors.deepForest,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: AppColors.deepForest.withValues(alpha: 0.28),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$itemCount jenis · $totalPcs pcs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.white.withValues(alpha: 0.78),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: _tabular,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatRupiah(totalAmount),
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    fontFeatures: _tabular,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        PressScale(
          child: FilledButton(
            onPressed: ButtonFeedback.delayed(onPay),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.white,
              minimumSize: const Size(104, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Bayar →',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
          ),
        ),
      ],
    ),
  );
}
