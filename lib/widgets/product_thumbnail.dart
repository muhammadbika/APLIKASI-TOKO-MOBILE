import 'package:material_ui/material_ui.dart';

import 'product_image.dart';

/// Backward-compatible name for callers that still use ProductThumbnail.
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail({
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
  Widget build(BuildContext context) => ProductImage(
    imageBase64: imageBase64,
    imageAssetPath: imageAssetPath,
    category: category,
    width: width,
    height: height,
    iconSize: iconSize,
    borderRadius: borderRadius,
  );
}
