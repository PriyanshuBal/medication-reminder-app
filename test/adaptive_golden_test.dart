import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/medication.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/screens/medications_screen.dart';
import 'package:medication_reminder_app/screens/sharing_screen.dart';
import 'package:medication_reminder_app/screens/today_screen.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:medication_reminder_app/theme/app_theme.dart';
import 'package:medication_reminder_app/widgets/export_schedule_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fixtures/dev_fixtures.dart';

class _ViewportSpec {
  const _ViewportSpec(this.name, this.size);
  final String name;
  final Size size;
}

const _viewports = [
  _ViewportSpec('phone_portrait', Size(390, 844)),
  _ViewportSpec('phone_landscape', Size(844, 390)),
  _ViewportSpec('small_tablet', Size(768, 1024)),
  _ViewportSpec('ipad_landscape', Size(1194, 834)),
  _ViewportSpec('foldable_unfolded', Size(673, 841)),
  _ViewportSpec('desktop', Size(1280, 800)),
];

const _textScales = [1.0, 2.0];

Future<MedicationController> _seededController() async {
  SharedPreferences.setMockInitialValues({});
  final storage = StorageService();
  final fixture = DevFixtures.buildSampleDataset();
  final longNameMed = Medication(
    id: 'long-name-med',
    name: 'Telmisartan 40 mg + Chlorthalidone 12.5 mg Extended Release',
    dosage: '1',
    unit: 'tablet',
    form: MedicationForm.tablet,
    instructions: 'Take after morning breakfast with a full glass of water',
    colorValue: 0xFF00E5FF,
    stockCount: 4,
    lowStockThreshold: 7,
    scheduleTimes: const [DoseTime(hour: 8, minute: 30)],
    daysOfWeek: const [],
    isActive: true,
    notes: 'Doctor follow-up in 30 days.',
    createdAt: DateTime.now(),
  );
  await storage.saveMedications([...fixture.medications, longNameMed]);
  await storage.saveDoseLogs(fixture.doseLogs);
  await storage.markInitialized();

  final controller = MedicationController(storageService: storage);
  await controller.initialize();
  return controller;
}

Future<void> _pumpAndAssertNoOverflow(
  WidgetTester tester, {
  required Widget screen,
  required MedicationController controller,
  required Size size,
  required ThemeData theme,
  required double textScale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  await tester.pumpWidget(
    ChangeNotifierProvider<MedicationController>.value(
      value: controller,
      child: MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(body: screen),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));

  final exception = tester.takeException();
  expect(
    exception,
    isNull,
    reason: 'Unexpected exception/overflow at $size '
        '(${theme.brightness.name}, ${textScale}x): $exception',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MedicationController controller;

  setUpAll(() async {
    controller = await _seededController();
  });

  final screens = <String, Widget Function()>{
    'Today': () => TodayScreen(onAddMedication: () {}),
    'Schedule': () => MedicationsScreen(
          onAddMedication: () {},
          onEditMedication: (_) {},
        ),
    'Export': () => const ExportScheduleSheet(),
    'Sharing': () => const SharingScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets(
      '${entry.key} renders with zero overflow across 6 sizes, light/dark, 1x/2x',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final vp in _viewports) {
          for (final isDark in [false, true]) {
            for (final scale in _textScales) {
              await _pumpAndAssertNoOverflow(
                tester,
                screen: entry.value(),
                controller: controller,
                size: vp.size,
                theme: isDark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
                textScale: scale,
              );
            }
          }
        }
      },
    );
  }
}
