import 'package:medication_reminder_app/models/dose_log.dart';
import 'package:medication_reminder_app/models/medication.dart';

/// Development and test-only fixtures.
///
/// Kept strictly under `test/fixtures/` so production builds under `lib/`
/// never bundle or auto-insert sample records.
class DevFixtures {
  DevFixtures._();

  static ({List<Medication> medications, Map<String, DoseLog> doseLogs})
      buildSampleDataset({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDate = today.subtract(const Duration(days: 6));

    final vitaminD = Medication(
      id: 'fixture-vitamin-d3',
      name: 'Vitamin D3',
      dosage: '1000',
      unit: 'IU',
      form: MedicationForm.capsule,
      instructions: 'Take with breakfast',
      colorValue: 0xFFFFB020,
      stockCount: 24,
      lowStockThreshold: 7,
      scheduleTimes: const [DoseTime(hour: 8, minute: 0)],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Development fixture record',
      createdAt: startDate,
    );

    final lisinopril = Medication(
      id: 'fixture-lisinopril',
      name: 'Lisinopril',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      instructions: 'Take with a full glass of water',
      colorValue: 0xFF00E5FF,
      stockCount: 18,
      lowStockThreshold: 7,
      scheduleTimes: const [
        DoseTime(hour: 8, minute: 30),
        DoseTime(hour: 20, minute: 30),
      ],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Development fixture record',
      createdAt: startDate,
    );

    final omega3 = Medication(
      id: 'fixture-omega-3',
      name: 'Omega-3 Fish Oil',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.capsule,
      instructions: 'Take after lunch',
      colorValue: 0xFF3B82F6,
      stockCount: 5,
      lowStockThreshold: 7,
      scheduleTimes: const [DoseTime(hour: 13, minute: 30)],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Development fixture record (low stock)',
      createdAt: startDate,
    );

    final meds = [vitaminD, lisinopril, omega3];
    final logs = <String, DoseLog>{};

    for (var dayOffset = 6; dayOffset >= 1; dayOffset--) {
      final date = today.subtract(Duration(days: dayOffset));
      for (final med in meds) {
        for (final time in med.scheduleTimes) {
          final scheduled = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
          final id = DoseLog.buildId(med.id, scheduled);
          final skipped = dayOffset == 5 &&
              med.id == omega3.id &&
              time.hour == 13;
          logs[id] = DoseLog(
            id: id,
            medicationId: med.id,
            scheduledDateTime: scheduled,
            status: skipped ? DoseStatus.skipped : DoseStatus.taken,
            actionDateTime: scheduled.add(const Duration(minutes: 6)),
          );
        }
      }
    }

    return (medications: meds, doseLogs: logs);
  }
}
