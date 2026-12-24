import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import 'inventory_screen.dart';
import 'tab_placeholder_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  static const _tabs = <_TabInfo>[
    _TabInfo('Beranda', Icons.home_rounded, Icons.home_outlined),
    _TabInfo(
      'Kasir',
      Icons.point_of_sale_rounded,
      Icons.point_of_sale_outlined,
    ),
    _TabInfo('Barang', Icons.inventory_2_rounded, Icons.inventory_2_outlined),
    _TabInfo(
      'Keuangan',
      Icons.account_balance_wallet_rounded,
      Icons.account_balance_wallet_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const _HomeScreen(),
          TabPlaceholderScreen(
            title: _tabs[1].label,
            icon: _tabs[1].selectedIcon,
          ),
          const InventoryScreen(),
          TabPlaceholderScreen(
            title: _tabs[3].label,
            icon: _tabs[3].selectedIcon,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          for (final tab in _tabs)
            NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.selectedIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }
}

class _HomeScreen extends StatelessWidget {
  const _HomeScreen();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const BrandMark(size: 44),
                const SizedBox(width: 12),
                Text(
                  'Toko Andien',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {},
                  tooltip: 'Profil',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.forest,
                  ),
                  icon: const Icon(Icons.person_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: 30),
            Text('Beranda', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.deepForest,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -26,
                    top: -35,
                    child: Container(
                      width: 125,
                      height: 125,
                      decoration: BoxDecoration(
                        color: AppColors.forest.withValues(alpha: 0.75),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(height: 25),
                      Text(
                        'Toko Andien',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: AppColors.white, fontSize: 22),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Kelola tokomu dengan mudah',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.white.withValues(alpha: 0.76),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.72),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.spa_rounded,
                    color: AppColors.orange,
                    size: 30,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabInfo {
  const _TabInfo(this.label, this.selectedIcon, this.icon);

  final String label;
  final IconData selectedIcon;
  final IconData icon;
}
