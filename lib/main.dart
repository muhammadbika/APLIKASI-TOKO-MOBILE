import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'screens/main_shell.dart';

void main() {
  runApp(const TokoAndienApp());
}

class TokoAndienApp extends StatelessWidget {
  const TokoAndienApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Toko Andien',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const MainShell(),
    );
  }
}
