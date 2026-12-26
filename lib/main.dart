import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/medication_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/firebase_sync_adapter.dart';
import 'services/sync_coordinator.dart';
import 'services/telemetry_service.dart';
import 'theme/app_theme.dart';
import 'widgets/hud_components.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cloudSync = await FirebaseSyncAdapter.tryInitialize();
  await TelemetryService.instance.initialize(
    firebaseConfigured: cloudSync.isConfigured,
  );
  runApp(MedicationReminderApp(cloudSyncAdapter: cloudSync));
}

class MedicationReminderApp extends StatelessWidget {
  const MedicationReminderApp({
    super.key,
    this.cloudSyncAdapter = const UnconfiguredCloudSyncAdapter(),
  });

  final CloudSyncAdapter cloudSyncAdapter;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MedicationController>(
      create: (_) =>
          MedicationController(cloudSyncAdapter: cloudSyncAdapter)..initialize(),
      child: Consumer<MedicationController>(
        builder: (context, controller, _) {
          final Widget rootScreen;
          if (controller.isLoading) {
            rootScreen = const Scaffold(
              body: HudGridBackground(
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          } else if (controller.shouldShowAuthGate) {
            rootScreen = const AuthScreen(isLaunchGate: true);
          } else {
            rootScreen = const HomeShell();
          }

          return MaterialApp(
            title: 'MedPulse',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: controller.themeMode,
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: rootScreen,
            ),
          );
        },
      ),
    );
  }
}
