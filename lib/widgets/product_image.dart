import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/image_utils.dart';
import '../core/theme/app_theme.dart';

class ProductImage extends StatefulWidget {
  const ProductImage({
    required this.imageBase64,
    this.imageAssetPath,
    this.category = 'Umum',
    this.width,
    this.height,
    this.iconSize = 28,
    this.borderRadius = BorderRadius.zero,
    super.key,
  });

  final String? imageBase64;
  final String? imageAssetPath;
  final String category;
  final double? width;
  final double? height;
  final double iconSize;
  final BorderRadius borderRadius;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = tryDecodeBase64Image(widget.imageBase64);
  }

  @override
  void didUpdateWidget(covariant ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.imageBase64 != oldWidget.imageBase64) {
      _bytes = tryDecodeBase64Image(widget.imageBase64);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    var cacheWidth = _cacheDimension(widget.width, devicePixelRatio);
    var cacheHeight = _cacheDimension(widget.height, devicePixelRatio);
    if (cacheWidth != null && cacheHeight != null) {
      if (cacheWidth >= cacheHeight) {
        cacheHeight = null;
      } else {
        cacheWidth = null;
      }
    }

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: _bytes != null && _bytes!.isNotEmpty
            ? Image.memory(
                _bytes!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                cacheWidth: cacheWidth,
                cacheHeight: cacheHeight,
                errorBuilder: (_, _, _) => _assetImage(cacheWidth, cacheHeight),
              )
            : _assetImage(cacheWidth, cacheHeight),
      ),
    );
  }

  Widget _assetImage(int? cacheWidth, int? cacheHeight) {
    final path = widget.imageAssetPath;
    if (path == null || path.trim().isEmpty) return _placeholder();
    return Image.asset(
      path,
      fit: BoxFit.cover,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  int? _cacheDimension(double? logicalSize, double devicePixelRatio) {
    if (logicalSize == null || !logicalSize.isFinite || logicalSize <= 0) {
      return null;
    }
    return (logicalSize * devicePixelRatio).round().clamp(1, 4096).toInt();
  }

  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFFAF6EE),
    child: Center(
      child: Icon(
        _categoryIcon(widget.category),
        color: AppColors.forest.withValues(alpha: 0.55),
        size: widget.iconSize,
      ),
    ),
  );

  IconData _categoryIcon(String category) => switch (category.toLowerCase()) {
    'sembako' => Icons.grain_rounded,
    'minuman' => Icons.local_drink_outlined,
    'jajanan' => Icons.cookie_outlined,
    'bumbu dapur' => Icons.restaurant_outlined,
    'kebutuhan rumah' => Icons.home_outlined,
    'makanan' => Icons.restaurant_outlined,
    'perawatan' => Icons.spa_outlined,
    _ => Icons.inventory_2_outlined,
  };
}
