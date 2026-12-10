import 'package:material_ui/material_ui.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/cloudflare_service.dart';
import 'services/local_storage_service.dart';
import 'services/sync_manager.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final localStorage = LocalStorageService();
  final cloudflareService = CloudflareService();
  final syncManager = SyncManager(
    localStorage: localStorage,
    cloudflareService: cloudflareService,
  );
  final controller = AppController(
    localStorage: localStorage,
    cloudflareService: cloudflareService,
    syncManager: syncManager,
  );

  await controller.initialize();

  runApp(GazTakipApp(controller: controller));
}

class GazTakipApp extends StatelessWidget {
  const GazTakipApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode:
              controller.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: controller.isLoggedIn
              ? HomeShell(controller: controller)
              : LoginScreen(controller: controller),
        );
      },
    );
  }
}
