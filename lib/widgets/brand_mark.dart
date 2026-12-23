import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 44, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(Icons.spa_rounded, size: size * 0.56, color: AppColors.cream),
    );
  }
}
