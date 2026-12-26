import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/dose_log.dart';
import 'package:medication_reminder_app/models/medication.dart';
import 'package:medication_reminder_app/models/schedule.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/screens/medication_form_screen.dart';
import 'package:medication_reminder_app/services/notification_service.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:medication_reminder_app/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('everyNDays schedules accurate rolling occurrences from startDate', () {
    final now = DateTime(2026, 12, 25, 10, 0);
    final med = Medication(
      id: 'med-every-2',
      name: 'Vitamin D',
      dosage: '1000',
      unit: 'IU',
      form: MedicationForm.capsule,
      instructions: '',
      colorValue: 0xFF00E5FF,
      stockCount: 20,
      lowStockThreshold: 5,
      scheduleTimes: const [DoseTime(hour: 9, minute: 0)],
      daysOfWeek: const [],
      isActive: true,
      notes: '',
      createdAt: DateTime(2026, 12, 24),
      recurrence: RecurrenceType.everyNDays,
      intervalDays: 2,
      startDate: DateTime(2026, 12, 24),
      endDate: DateTime(2026, 12, 31),
    );

    final occ = NotificationService.nextAlarmDateTimesForMedication(
      medication: med,
      horizonDays: 14,
      nowOverride: now,
    );

    // Scheduled days from Dec 24 every 2 days up to Dec 31: Dec 24 (past), 26, 28, 30.
    final dates = occ
        .map((e) => '${e.date.year}-${e.date.month}-${e.date.day}')
        .toList();
    expect(dates, ['2026-12-26', '2026-12-28', '2026-12-30']);
  });

  test('weekly recurrence schedules only matching weekdays within bounds', () {
    final now = DateTime(2026, 12, 25, 8, 0); // Friday
    final med = Medication(
      id: 'med-weekly',
      name: 'Weekly Med',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      instructions: '',
      colorValue: 0xFF00E5FF,
      stockCount: 10,
      lowStockThreshold: 3,
      scheduleTimes: const [DoseTime(hour: 9, minute: 0)],
      daysOfWeek: const [DateTime.monday, DateTime.friday],
      isActive: true,
      notes: '',
      createdAt: DateTime(2026, 12, 25),
      recurrence: RecurrenceType.weekly,
      startDate: DateTime(2026, 12, 25),
      endDate: DateTime(2027, 1, 2),
    );

    final occ = NotificationService.nextAlarmDateTimesForMedication(
      medication: med,
      horizonDays: 14,
      nowOverride: now,
    );

    // Fri Dec 25, Mon Dec 28, Fri Jan 1
    expect(occ.length, 3);
    expect(occ[0].date, DateTime(2026, 12, 25));
    expect(occ[1].date, DateTime(2026, 12, 28));
    expect(occ[2].date, DateTime(2027, 1, 1));
  });

  test('dose taken yesterday never shows overdue even with UTC/stale log key',
      () async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final scheduledLocal =
        DateTime(yesterday.year, yesterday.month, yesterday.day, 9, 0);
    final med = Medication(
      id: 'med-yest',
      name: 'BP Tablet',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      instructions: '',
      colorValue: 0xFF00E5FF,
      stockCount: 30,
      lowStockThreshold: 7,
      scheduleTimes: const [DoseTime(hour: 9, minute: 0)],
      daysOfWeek: const [],
      isActive: true,
      notes: '',
      createdAt: yesterday.subtract(const Duration(days: 3)),
      startDate: yesterday.subtract(const Duration(days: 3)),
    );

    final storage = StorageService();
    await storage.saveMedications([med]);
    // Simulate a legacy/stale map key with UTC-serialized timestamp.
    await storage.saveDoseLogs({
      'stale_legacy_key': DoseLog(
        id: 'stale_legacy_key',
        medicationId: med.id,
        scheduledDateTime: scheduledLocal.toUtc(),
        status: DoseStatus.fromKey('TAKEN'),
        actionDateTime: scheduledLocal.toUtc(),
      ),
    });
    await storage.markInitialized();

    final controller = MedicationController(storageService: storage);
    await controller.initialize();

    final doses = controller.getDosesForDate(yesterday);
    expect(doses.length, 1);
    expect(doses.first.status, DoseStatus.taken);
    expect(doses.first.isOverdue, isFalse);
  });

  testWidgets('default single reminder time chip is enabled and not greyed out',
      (tester) async {
    final controller = MedicationController(storageService: StorageService());
    await controller.initialize();

    await tester.pumpWidget(
      ChangeNotifierProvider<MedicationController>.value(
        value: controller,
        child: MaterialApp(
          theme: AppTheme.darkTheme(),
          home: const MedicationFormScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chipFinder = find.byType(InputChip);
    await tester.scrollUntilVisible(
      chipFinder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(chipFinder, findsOneWidget);
    final chip = tester.widget<InputChip>(chipFinder);
    expect(chip.isEnabled, isTrue);
    expect(chip.onPressed, isNotNull);
  });

  test('signOut wipes all in-memory and persisted user data', () async {
    final storage = StorageService();
    final controller = MedicationController(storageService: storage);
    await controller.initialize();

    await controller.addMedication(
      Medication(
        id: '',
        name: 'Private Med',
        dosage: '10',
        unit: 'mg',
        form: MedicationForm.tablet,
        instructions: '',
        colorValue: 0xFF00E5FF,
        stockCount: 15,
        lowStockThreshold: 5,
        scheduleTimes: const [DoseTime(hour: 8, minute: 0)],
        daysOfWeek: const [],
        isActive: true,
        notes: '',
        createdAt: DateTime.now(),
      ),
    );
    expect(controller.medications.length, 1);

    await controller.signOut();

    expect(controller.medications, isEmpty);
    expect(controller.schedules, isEmpty);
    expect(controller.doseEvents, isEmpty);
    expect(controller.shareGrants, isEmpty);
    expect(controller.consentRecords, isEmpty);
    expect(controller.auditEvents, isEmpty);
    expect(await storage.loadMedications(), isEmpty);
    expect(await storage.loadDoseLogs(), isEmpty);
  });

  test('nextAlarmDateTime preserves exact wall-clock hour and minute', () {
    final now = DateTime(2026, 12, 26, 5, 0);
    final scheduled = NotificationService.nextAlarmDateTime(
      time: const DoseTime(hour: 6, minute: 0),
      nowOverride: now,
    );
    expect(scheduled.hour, 6);
    expect(scheduled.minute, 0);
    expect(scheduled.day, 26);

    // After 6:00 AM it advances to the next day at exactly 6:00 AM.
    final nextDay = NotificationService.nextAlarmDateTime(
      time: const DoseTime(hour: 6, minute: 0),
      nowOverride: DateTime(2026, 12, 26, 6, 1),
    );
    expect(nextDay.hour, 6);
    expect(nextDay.minute, 0);
    expect(nextDay.day, 27);
  });
}
