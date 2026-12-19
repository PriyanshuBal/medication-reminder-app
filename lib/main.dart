import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/medication_controller.dart';
import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MedicationReminderApp());
}

class MedicationReminderApp extends StatelessWidget {
  const MedicationReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MedicationController>(
      create: (_) => MedicationController()..initialize(),
      child: MaterialApp(
        title: 'Medication Reminder',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: ThemeMode.system,
        home: const HomeShell(),
      ),
    );
  }
}
