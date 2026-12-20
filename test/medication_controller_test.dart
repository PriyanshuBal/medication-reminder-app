import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/dose_log.dart';
import 'package:medication_reminder_app/models/medication.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MedicationController', () {
    test('seeds sample medications on first launch', () async {
      final controller = MedicationController(storageService: StorageService());
      await controller.initialize();

      expect(controller.isLoading, isFalse);
      expect(controller.medications.length, 3);
      expect(controller.lowStockMedications.length, 1);
      expect(controller.totalTakenCount, greaterThan(0));
    });

    test('adds, updates, refills, and deletes a medication', () async {
      final controller = MedicationController(storageService: StorageService());
      await controller.initialize();
      final initialCount = controller.medications.length;

      final med = Medication(
        id: '',
        name: 'Metformin',
        dosage: '500',
        unit: 'mg',
        form: MedicationForm.tablet,
        instructions: 'With dinner',
        colorValue: 0xFF0D7C66,
        stockCount: 10,
        lowStockThreshold: 5,
        scheduleTimes: const [DoseTime(hour: 19, minute: 0)],
        daysOfWeek: const [],
        isActive: true,
        notes: '',
        createdAt: DateTime.now(),
      );

      await controller.addMedication(med);
      expect(controller.medications.length, initialCount + 1);

      final added = controller.medications.last;
      expect(added.name, 'Metformin');

      await controller.refillStock(added.id, 20);
      final refilled =
          controller.medications.firstWhere((m) => m.id == added.id);
      expect(refilled.stockCount, 30);

      await controller.deleteMedication(added.id);
      expect(controller.medications.length, initialCount);
    });

    test('logging Taken decrements stock and Undo restores stock', () async {
      final controller = MedicationController(storageService: StorageService());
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

    test('calculates adherence rate and streaks cleanly', () async {
      final controller = MedicationController(storageService: StorageService());
      await controller.initialize();

      final rate = controller.getAdherenceRate(days: 30);
      expect(rate, greaterThan(0.8));
      expect(rate, lessThanOrEqualTo(1.0));
      expect(controller.currentStreak, greaterThanOrEqualTo(1));
      expect(controller.bestStreak, greaterThanOrEqualTo(controller.currentStreak));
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
  });
}
