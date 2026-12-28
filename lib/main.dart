import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_preview/device_preview.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/shop_repository.dart';
import 'firebase_options.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final startup = _initializeFirebase();
  runApp(
    DevicePreview(
      enabled: !kReleaseMode,
      builder: (_) => TokoAndienApp(startup: startup),
    ),
  );
}

class TokoAndienApp extends StatelessWidget {
  const TokoAndienApp({this.repository, this.startup, super.key});

  final ShopRepository? repository;
  final Future<ShopRepository>? startup;

  @override
  Widget build(BuildContext context) {
    final repo = repository;
    return Provider<ShopRepository>(
      create: (_) => repo ?? ShopRepository(),
      child: MaterialApp(
        title: 'Toko Andien',
        debugShowCheckedModeBanner: false,
        locale: DevicePreview.locale(context),
        builder: DevicePreview.appBuilder,
        theme: AppTheme.light,
        home: startup == null
            ? const MainShell()
            : FutureBuilder<ShopRepository>(
                future: startup,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const _StartupErrorScreen();
                  }
                  if (!snapshot.hasData) return const SplashScreen();
                  return _AppHome(repository: snapshot.data!);
                },
              ),
      ),
    );
  }
}

Future<ShopRepository> _initializeFirebase() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  final auth = FirebaseAuth.instance;
  var uid = auth.currentUser?.uid;
  if (uid == null) {
    try {
      final credential = await auth.signInAnonymously();
      uid = credential.user?.uid;
    } catch (_) {
      // First launch can be offline; the repository retries anonymous sign-in when used.
    }
  }
  final repository = ShopRepository(uid: uid);
  try {
    await repository.seedDefaultCatalogIfNeeded();
    await repository.migrateDefaultCatalogImagePaths();
  } catch (_) {
    // The app remains usable if a first-start catalog write cannot be queued.
  }
  return repository;
}

class _AppHome extends StatelessWidget {
  const _AppHome({required this.repository});

  final ShopRepository repository;

  @override
  Widget build(BuildContext context) => Provider<ShopRepository>.value(
    value: repository,
    child: const MainShell(),
  );
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppColors.deepForest,
    body: Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Firebase belum siap. Periksa koneksi lalu buka kembali aplikasi.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.white),
        ),
      ),
    ),
  );
}
