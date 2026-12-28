import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class AppLottie extends StatelessWidget {
  const AppLottie({
    required this.asset,
    required this.fallbackIcon,
    this.size = 64,
    this.fallbackColor = AppColors.cream,
    this.repeat = true,
    super.key,
  });

  final String asset;
  final IconData fallbackIcon;
  final double size;
  final Color fallbackColor;
  final bool repeat;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Lottie.asset(
      asset,
      repeat: repeat,
      errorBuilder: (context, error, stackTrace) =>
          Icon(fallbackIcon, size: size * 0.62, color: fallbackColor),
    ),
  );
}
