import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class TabPlaceholderScreen extends StatelessWidget {
  const TabPlaceholderScreen({
    required this.title,
    required this.icon,
    super.key,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            Expanded(
              child: Center(
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(icon, size: 42, color: AppColors.forest),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
