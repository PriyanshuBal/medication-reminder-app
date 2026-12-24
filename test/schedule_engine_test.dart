import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/dose_event.dart';
import 'package:medication_reminder_app/models/schedule.dart';
import 'package:medication_reminder_app/services/notification_service.dart';
import 'package:medication_reminder_app/services/schedule_engine.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ScheduleEngine.ensureTimeZonesInitialized();
  });

  group('ScheduleEngine recurrence & validation', () {
    test('rejects empty times, duplicate times, invalid end date, and long notes',
        () {
      final base = Schedule(
        id: 's1',
        medicationId: 'm1',
        startDate: DateTime(2026, 12, 1),
        timezone: 'Asia/Kolkata',
        recurrence: RecurrenceType.daily,
        times: const ['08:00'],
        mealRelation: MealRelation.afterFood,
        isActive: true,
      );

      expect(
        () => base.copyWith(times: const []).validate(),
        throwsA(isA<ScheduleValidationException>()),
      );
      expect(
        () => base.copyWith(times: const ['08:00', '08:00']).validate(),
        throwsA(isA<ScheduleValidationException>()),
      );
      expect(
        () => base.copyWith(endDate: DateTime(2026, 12, 1)).validate(),
        throwsA(isA<ScheduleValidationException>()),
      );
      expect(
        () => base.copyWith(notes: 'x' * 281).validate(),
        throwsA(isA<ScheduleValidationException>()),
      );
    });

    test('every_n_days computes accurately from start_date', () {
      final schedule = Schedule(
        id: 's-every3',
        medicationId: 'm1',
        startDate: DateTime(2026, 12, 1),
        timezone: 'Asia/Kolkata',
        recurrence: RecurrenceType.everyNDays,
        intervalDays: 3,
        times: const ['09:00'],
        mealRelation: MealRelation.withFood,
        isActive: true,
      );

      final events = ScheduleEngine.regenerateRollingWindow(
        schedule: schedule,
        existingEvents: const [],
        fromUtc: DateTime.utc(2026, 12, 1, 0, 0),
        windowDays: 14,
      );

      // Days 1, 4, 7, 10, 13 (5 occurrences inside 14-day window)
      expect(events.length, 5);
      final ist = tz.getLocation('Asia/Kolkata');
      final days = events
          .map((e) => tz.TZDateTime.from(e.scheduledAt, ist).day)
          .toList();
      expect(days, [1, 4, 7, 10, 13]);
    });

    test('weekly recurrence generates only matching weekdays', () {
      final schedule = Schedule(
        id: 's-weekly',
        medicationId: 'm1',
        startDate: DateTime(2026, 12, 7), // Monday
        timezone: 'Asia/Kolkata',
        recurrence: RecurrenceType.weekly,
        daysOfWeek: const [DateTime.monday, DateTime.wednesday, DateTime.friday],
        times: const ['08:00'],
        mealRelation: MealRelation.beforeFood,
        isActive: true,
      );

      final events = ScheduleEngine.regenerateRollingWindow(
        schedule: schedule,
        existingEvents: const [],
        fromUtc: DateTime.utc(2026, 12, 7, 0, 0),
        windowDays: 14,
      );

      expect(events.length, 6);
    });
  });

  group('DST transition safety', () {
    test('America/New_York spring-forward keeps local 08:00 unchanged', () {
      // US DST starts Sunday 2026-03-08 at 02:00 (EST -05:00 -> EDT -04:00)
      final beforeDstUtc = ScheduleEngine.localWallTimeToUtc(
        localDate: DateTime(2026, 3, 7),
        hhmm: '08:00',
        ianaTimezone: 'America/New_York',
      );
      final afterDstUtc = ScheduleEngine.localWallTimeToUtc(
        localDate: DateTime(2026, 3, 8),
        hhmm: '08:00',
        ianaTimezone: 'America/New_York',
      );

      expect(beforeDstUtc.hour, 13); // 08:00 EST = 13:00 UTC
      expect(afterDstUtc.hour, 12); // 08:00 EDT = 12:00 UTC
      expect(afterDstUtc.difference(beforeDstUtc), const Duration(hours: 23));
    });

    test('Asia/Kolkata stays fixed at UTC+05:30 across the year', () {
      final winterUtc = ScheduleEngine.localWallTimeToUtc(
        localDate: DateTime(2026, 1, 15),
        hhmm: '08:30',
        ianaTimezone: 'Asia/Kolkata',
      );
      final summerUtc = ScheduleEngine.localWallTimeToUtc(
        localDate: DateTime(2026, 7, 15),
        hhmm: '08:30',
        ianaTimezone: 'Asia/Kolkata',
      );

      expect(winterUtc.hour, 3);
      expect(winterUtc.minute, 0);
      expect(summerUtc.hour, 3);
      expect(summerUtc.minute, 0);
    });
  });

  group('Missed doses, history immutability & meal flags', () {
    test('marks pending dose as missed only after 120-minute grace period', () {
      final base = DateTime.utc(2026, 12, 24, 8, 0);
      final events = [
        DoseEvent(
          id: 'e-old',
          scheduleId: 's1',
          scheduledAt: base,
          status: DoseEventStatus.pending,
        ),
        DoseEvent(
          id: 'e-recent',
          scheduleId: 's1',
          scheduledAt: base.add(const Duration(minutes: 90)),
          status: DoseEventStatus.pending,
        ),
        DoseEvent(
          id: 'e-taken',
          scheduleId: 's1',
          scheduledAt: base,
          status: DoseEventStatus.taken,
          actionedAt: base.add(const Duration(minutes: 5)),
        ),
      ];

      final evaluated = ScheduleEngine.evaluateMissedEvents(
        events: events,
        nowUtc: base.add(const Duration(minutes: 121)),
      );

      expect(evaluated[0].status, DoseEventStatus.missed);
      expect(evaluated[1].status, DoseEventStatus.pending);
      expect(evaluated[2].status, DoseEventStatus.taken);
    });

    test('editing a schedule preserves past DoseEvent history', () {
      final pastEvent = DoseEvent(
        id: 'past-1',
        scheduleId: 's1',
        scheduledAt: DateTime.utc(2026, 12, 20, 3, 0),
        status: DoseEventStatus.taken,
        actionedAt: DateTime.utc(2026, 12, 20, 3, 5),
      );

      final editedSchedule = Schedule(
        id: 's1',
        medicationId: 'm1',
        startDate: DateTime(2026, 12, 1),
        timezone: 'Asia/Kolkata',
        recurrence: RecurrenceType.daily,
        times: const ['21:00'],
        mealRelation: MealRelation.afterFood,
        isActive: true,
      );

      final regenerated = ScheduleEngine.regenerateRollingWindow(
        schedule: editedSchedule,
        existingEvents: [pastEvent],
        fromUtc: DateTime.utc(2026, 12, 24, 0, 0),
        windowDays: 14,
      );

      expect(regenerated.any((e) => e.id == 'past-1' && e.status == DoseEventStatus.taken), isTrue);
      expect(regenerated.where((e) => e.status == DoseEventStatus.pending).length, 14);
    });

    test('meal flag persists in StorageService and formats notification text',
        () async {
      final storage = StorageService();
      final schedule = Schedule(
        id: 's-meal',
        medicationId: 'm1',
        startDate: DateTime(2026, 12, 24),
        timezone: 'Asia/Kolkata',
        recurrence: RecurrenceType.daily,
        times: const ['20:00'],
        mealRelation: MealRelation.afterFood,
        notes: 'With warm water',
        isActive: true,
      );

      await storage.saveSchedules([schedule]);
      final loaded = await storage.loadSchedules();
      expect(loaded.single.mealRelation, MealRelation.afterFood);
      expect(
        loaded.single.mealRelation.formatReminderBody('Telma CT 40'),
        'Take Telma CT 40 after food.',
      );
      expect(
        NotificationService.buildCaregiverMissedAlertBody(
          includeMedicationName: false,
          medicationName: 'Telma CT 40',
        ),
        'A scheduled dose was missed.',
      );
    });
  });
}
