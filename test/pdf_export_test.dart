import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/medication.dart';
import 'package:medication_reminder_app/models/schedule.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/services/pdf_export_service.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PdfExportService (Feature 2)', () {
    test('builds valid 30-day PDF with 5 meds including a 60-char name',
        () async {
      final service = PdfExportService();
      const longName =
          'Telmisartan Chlorthalidone Extended Release Cardiology 40mgX';
      expect(longName.length, 60);

      final meds = [
        Medication(
          id: 'm1',
          name: longName,
          composition: 'Telmisartan 40 mg + Chlorthalidone 12.5 mg',
          dosage: '40',
          unit: 'mg',
          form: MedicationForm.tablet,
          instructions: 'Take after breakfast',
          colorValue: 0xFF00E5FF,
          stockCount: 30,
          lowStockThreshold: 7,
          scheduleTimes: const [
            DoseTime(hour: 8, minute: 0),
            DoseTime(hour: 20, minute: 0),
          ],
          daysOfWeek: const [],
          isActive: true,
          notes: 'Monitor BP weekly',
          createdAt: DateTime(2026, 11, 20),
          mealRelation: MealRelation.afterFood,
        ),
        for (var i = 2; i <= 5; i++)
          Medication(
            id: 'm$i',
            name: 'Medication Sample #$i',
            composition: 'Active ingredient #$i',
            dosage: '${i * 100}',
            unit: 'mg',
            form: MedicationForm.capsule,
            instructions: '',
            colorValue: 0xFF3B82F6,
            stockCount: 20,
            lowStockThreshold: 5,
            scheduleTimes: const [DoseTime(hour: 9, minute: 30)],
            daysOfWeek: const [],
            isActive: true,
            notes: '',
            createdAt: DateTime(2026, 11, 20),
            mealRelation: MealRelation.withFood,
          ),
      ];

      final now = DateTime(2026, 12, 24, 8, 30);
      final bytes = await service.buildSchedulePdf(
        medications: meds,
        range: ExportRange.last30Days,
        adherence: const PdfAdherenceSummary(
          takenCount: 140,
          skippedCount: 6,
          missedCount: 4,
        ),
        patientDisplayName: 'A. Patient',
        timezoneLabel: 'UTC+05:30',
        generatedAt: now,
      );

      expect(bytes, isNotEmpty);
      // PDF magic header "%PDF"
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(PdfExportService.buildFileName(now), 'medschedule_20261224.pdf');
      expect(
        PdfExportService.disclaimerFooter,
        contains('Not a prescription. Verify with your clinician.'),
      );
    });

    test('records privacy-safe audit event (timestamp + range only)', () async {
      final storage = StorageService();
      final controller = MedicationController(storageService: storage);
      await controller.initialize();

      await controller.generateSchedulePdf(
        range: ExportRange.last7Days,
        generatedAt: DateTime(2026, 12, 24, 9, 0),
      );

      expect(controller.auditEvents.length, 1);
      final audit = controller.auditEvents.single;
      expect(audit.action, 'pdf_export');
      expect(audit.rangeKey, 'last_7_days');
      // Verify no medication content keys exist in JSON.
      final json = audit.toJson();
      expect(json.keys.toSet(), {'id', 'action', 'timestamp_utc', 'range_key'});
    });

    test('enforces export rate limit', () async {
      final service = PdfExportService(maxExportsPerMinute: 2);
      final now = DateTime.utc(2026, 12, 24, 9, 0);
      const summary = PdfAdherenceSummary(
        takenCount: 0,
        skippedCount: 0,
        missedCount: 0,
      );

      await service.buildSchedulePdf(
        medications: const [],
        range: ExportRange.activeOnly,
        adherence: summary,
        generatedAt: now,
      );
      await service.buildSchedulePdf(
        medications: const [],
        range: ExportRange.activeOnly,
        adherence: summary,
        generatedAt: now.add(const Duration(seconds: 5)),
      );

      expect(
        () => service.buildSchedulePdf(
          medications: const [],
          range: ExportRange.activeOnly,
          adherence: summary,
          generatedAt: now.add(const Duration(seconds: 10)),
        ),
        throwsA(isA<ExportRateLimitException>()),
      );
    });
  });
}
