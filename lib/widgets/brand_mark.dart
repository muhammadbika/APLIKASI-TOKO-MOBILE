import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 44, super.key});

  static const assetPath = 'assets/images/logo_aplikasi_512.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.24);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        color: AppColors.white,
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.forest,
            alignment: Alignment.center,
            child: Icon(
              Icons.spa_rounded,
              size: size * 0.56,
              color: AppColors.cream,
            ),
          ),
        ),
      ),
    );
  }
}
