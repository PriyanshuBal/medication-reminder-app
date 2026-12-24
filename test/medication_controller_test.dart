import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/dose_log.dart';
import 'package:medication_reminder_app/models/medication.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/services/indian_medicines_catalog.dart';
import 'package:medication_reminder_app/services/medicine_database_service.dart';
import 'package:medication_reminder_app/services/notification_service.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'fixtures/dev_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<StorageService> seededStorage() async {
    final storage = StorageService();
    final fixture = DevFixtures.buildSampleDataset();
    await storage.saveMedications(fixture.medications);
    await storage.saveDoseLogs(fixture.doseLogs);
    await storage.markInitialized();
    return storage;
  }

  group('MedicationController', () {
    test('starts completely empty on first production launch (no sample data)',
        () async {
      final controller = MedicationController(storageService: StorageService());
      await controller.initialize();

      expect(controller.isLoading, isFalse);
      expect(controller.medications, isEmpty);
      expect(controller.lowStockMedications, isEmpty);
      expect(controller.totalTakenCount, 0);
      expect(controller.getAdherenceRate(days: 30), 0.0);
    });

    test('adds, updates, refills, and deletes a medication', () async {
      final controller = MedicationController(storageService: StorageService());
      await controller.initialize();

      final med = Medication(
        id: '',
        name: 'Metformin',
        dosage: '500',
        unit: 'mg',
        form: MedicationForm.tablet,
        instructions: 'With dinner',
        colorValue: 0xFF00E5FF,
        stockCount: 10,
        lowStockThreshold: 5,
        scheduleTimes: const [DoseTime(hour: 19, minute: 0)],
        daysOfWeek: const [],
        isActive: true,
        notes: '',
        createdAt: DateTime.now(),
      );

      await controller.addMedication(med);
      expect(controller.medications.length, 1);

      final added = controller.medications.first;
      expect(added.name, 'Metformin');

      await controller.refillStock(added.id, 20);
      final refilled =
          controller.medications.firstWhere((m) => m.id == added.id);
      expect(refilled.stockCount, 30);

      await controller.deleteMedication(added.id);
      expect(controller.medications, isEmpty);
    });

    test('logging Taken decrements stock and Undo restores stock', () async {
      final storage = await seededStorage();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      final today = DateTime.now();
      final doses = controller.getDosesForDate(today);
      expect(doses, isNotEmpty);

      final target = doses.first;
      final stockBefore = target.medication.stockCount;

      await controller.logDoseStatus(target, DoseStatus.taken);
      final afterTake = controller.getDosesForDate(today).first;
      expect(afterTake.status, DoseStatus.taken);
      expect(afterTake.medication.stockCount, stockBefore - 1);

      await controller.logDoseStatus(afterTake, DoseStatus.pending);
      final afterUndo = controller.getDosesForDate(today).first;
      expect(afterUndo.status, DoseStatus.pending);
      expect(afterUndo.medication.stockCount, stockBefore);
    });

    test('calculates adherence rate and streaks cleanly from fixture records',
        () async {
      final storage = await seededStorage();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      final rate = controller.getAdherenceRate(days: 30);
      expect(rate, greaterThan(0.8));
      expect(rate, lessThanOrEqualTo(1.0));
      expect(controller.currentStreak, greaterThanOrEqualTo(1));
      expect(
        controller.bestStreak,
        greaterThanOrEqualTo(controller.currentStreak),
      );
    });

    test('exports, inspects, and safely merges JSON backup snapshots',
        () async {
      final storage = await seededStorage();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      final inspectionBefore = await controller.inspectStorage();
      expect(inspectionBefore.medicationCount, 3);
      expect(inspectionBefore.doseLogCount, greaterThan(0));

      final backupJson = await controller.exportBackup();
      expect(backupJson, contains('"schemaVersion": 2'));

      // Reset prefs to simulate restoring onto a device that already has 1 user med.
      SharedPreferences.setMockInitialValues({});
      final freshStorage = StorageService();
      final freshController =
          MedicationController(storageService: freshStorage);
      await freshController.initialize();
      await freshController.addMedication(
        Medication(
          id: '',
          name: 'User Custom Med',
          dosage: '250',
          unit: 'mg',
          form: MedicationForm.tablet,
          instructions: '',
          colorValue: 0xFF9D6BFF,
          stockCount: 15,
          lowStockThreshold: 3,
          scheduleTimes: const [DoseTime(hour: 9, minute: 0)],
          daysOfWeek: const [],
          isActive: true,
          notes: '',
          createdAt: DateTime.now(),
        ),
      );

      await freshController.importBackup(backupJson, merge: true);
      final inspectionAfter = await freshController.inspectStorage();
      expect(inspectionAfter.hasSafetyBackup, isTrue);
      expect(freshController.medications.length, 4);
      expect(
        freshController.medications.any((m) => m.name == 'User Custom Med'),
        isTrue,
      );

      // Rollback to the safety snapshot captured prior to import.
      final rolledBack = await freshController.restoreFromSafetyBackup();
      expect(rolledBack, isTrue);
      expect(freshController.medications.length, 1);
      expect(freshController.medications.first.name, 'User Custom Med');
    });

    test('toggles and persists light/dark theme mode', () async {
      final storage = StorageService();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      expect(controller.isDarkMode, isTrue);

      await controller.toggleThemeMode();
      expect(controller.isDarkMode, isFalse);

      final reloaded = MedicationController(storageService: storage);
      await reloaded.initialize();
      expect(reloaded.isDarkMode, isFalse);
    });

    test('auth gate prompts on first launch and persists guest mode choice',
        () async {
      final storage = StorageService();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      expect(controller.shouldShowAuthGate, isTrue);
      expect(controller.hasChosenGuest, isFalse);

      await controller.continueAsGuest();
      expect(controller.shouldShowAuthGate, isFalse);
      expect(controller.hasChosenGuest, isTrue);

      final reloaded = MedicationController(storageService: storage);
      await reloaded.initialize();
      expect(reloaded.shouldShowAuthGate, isFalse);
    });
  });

  group('NotificationService timezone scheduling', () {
    test('nextAlarmDateTime matches exact local wall-clock instant in IST (+05:30)',
        () {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

      // Simulated device local time: 2026-12-22 00:00
      final fakeNow = DateTime(2026, 12, 22, 0, 0);
      final targetTime = const DoseTime(hour: 0, minute: 2);
      final scheduled = NotificationService.nextAlarmDateTime(
        time: targetTime,
        nowOverride: fakeNow,
      );

      final expectedEpoch = DateTime(2026, 12, 22, 0, 2).millisecondsSinceEpoch;
      expect(scheduled.millisecondsSinceEpoch, expectedEpoch);
      expect(
        scheduled.difference(tz.TZDateTime.from(fakeNow, tz.local)),
        const Duration(minutes: 2),
      );
    });

    test('nextAlarmDateTime rolls over to tomorrow if time already passed today',
        () {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

      final fakeNow = DateTime(2026, 12, 22, 10, 30);
      final targetTime = const DoseTime(hour: 8, minute: 0);
      final scheduled = NotificationService.nextAlarmDateTime(
        time: targetTime,
        nowOverride: fakeNow,
      );

      final expected = DateTime(2026, 12, 23, 8, 0);
      expect(scheduled.millisecondsSinceEpoch, expected.millisecondsSinceEpoch);
    });
  });

  group('MedicineDatabaseService parsing', () {
    test('maps dosage forms accurately', () {
      expect(
        MedicineDatabaseService.parseForm('CAPSULE, DELAYED RELEASE'),
        MedicationForm.capsule,
      );
      expect(
        MedicineDatabaseService.parseForm('ORAL SYRUP SOLUTION'),
        MedicationForm.liquid,
      );
      expect(
        MedicineDatabaseService.parseForm('OPHTHALMIC DROPS'),
        MedicationForm.drops,
      );
      expect(
        MedicineDatabaseService.parseForm('METERED INHALER AEROSOL'),
        MedicationForm.inhaler,
      );
      expect(
        MedicineDatabaseService.parseForm('INJECTION, SOLUTION'),
        MedicationForm.injection,
      );
      expect(
        MedicineDatabaseService.parseForm('TABLET, FILM COATED'),
        MedicationForm.tablet,
      );
    });

    test('parses strength strings into dosage and unit', () {
      final s1 = MedicineDatabaseService.parseStrength('500 mg');
      expect(s1.dosage, '500');
      expect(s1.unit, 'mg');

      final s2 = MedicineDatabaseService.parseStrength('1000 IU');
      expect(s2.dosage, '1000');
      expect(s2.unit, 'IU');
    });

    test('generates dashed FDA NDC candidates from UPC-12 / EAN-13 barcode', () {
      final candidates =
          MedicineDatabaseService.buildNdcCandidates('0300090045011');
      expect(candidates, contains('0009-0045-01'));
      expect(candidates, contains('00090-045-01'));
    });

    test('finds Indian medicines like Telma CT 40 and Dolo 650 offline', () {
      final telma = IndianMedicinesCatalog.search('Telma CT 40');
      expect(telma, isNotEmpty);
      expect(telma.first.name, contains('Telma CT 40'));
      expect(telma.first.dosage, '40');
      expect(telma.first.genericName, contains('Telmisartan'));

      final dolo = IndianMedicinesCatalog.search('dolo 650');
      expect(dolo, isNotEmpty);
      expect(dolo.first.name, 'Dolo 650');
    });

    test('matches raw OCR strip text against Indian medicines catalog', () {
      const stripText = 'Rx\nTELMA-CT 40/12.5\nTelmisartan & Chlorthalidone Tablets\nGlenmark';
      final matches = IndianMedicinesCatalog.matchOcrText(stripText);
      expect(matches, isNotEmpty);
      expect(matches.first.name, 'Telma CT 40/12.5');
    });
  });
}
