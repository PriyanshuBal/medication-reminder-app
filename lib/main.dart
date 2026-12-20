import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/medication_controller.dart';
import 'screens/home_shell.dart';
import 'services/firebase_sync_adapter.dart';
import 'services/sync_coordinator.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cloudSync = await FirebaseSyncAdapter.tryInitialize();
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
          return MaterialApp(
            title: 'Medication Reminder',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: controller.themeMode,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
