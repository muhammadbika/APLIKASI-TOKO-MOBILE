import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../widgets/app_lottie.dart';
import '../widgets/brand_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.textPrimary],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const BrandMark(size: 84),
            ),
            const SizedBox(height: 20),
            const Text(
              'Toko Andien',
              style: TextStyle(
                color: AppColors.surface,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(height: 8),
            const AppLottie(
              asset: 'assets/lottie/loading.json',
              fallbackIcon: Icons.storefront_rounded,
              fallbackColor: AppColors.accentMint,
              size: 64,
            ),
          ],
        ),
      ),
    ),
  );
}
