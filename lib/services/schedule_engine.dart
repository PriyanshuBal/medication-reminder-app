import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/dose_event.dart';
import '../models/schedule.dart';

/// DST-safe rolling schedule generator and missed-dose evaluator.
///
/// Always stores schedule times as local wall-clock strings (`HH:mm`) paired
/// with an IANA timezone string, computing UTC instants on the fly via
/// `timezone` so daylight-saving transitions never shift a dose's local time.
class ScheduleEngine {
  ScheduleEngine._();

  static const int defaultWindowDays = 14;
  static const Duration defaultMissedGracePeriod = Duration(minutes: 120);

  static bool _tzReady = false;

  static void ensureTimeZonesInitialized() {
    if (_tzReady) return;
    tz.initializeTimeZones();
    _tzReady = true;
  }

  /// Resolves an IANA timezone name safely, falling back to `UTC` if unknown.
  static tz.Location resolveLocation(String ianaName) {
    ensureTimeZonesInitialized();
    try {
      return tz.getLocation(ianaName);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// Converts a local calendar date + `HH:mm` wall-clock string inside [ianaTimezone]
  /// into its exact UTC [DateTime].
  static DateTime localWallTimeToUtc({
    required DateTime localDate,
    required String hhmm,
    required String ianaTimezone,
  }) {
    final location = resolveLocation(ianaTimezone);
    final parts = hhmm.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    final zoned = tz.TZDateTime(
      location,
      localDate.year,
      localDate.month,
      localDate.day,
      hour,
      minute,
    );
    return zoned.toUtc();
  }

  /// Returns whether [schedule] fires on the given calendar [date] (date-only).
  static bool isScheduleActiveOnDate(Schedule schedule, DateTime date) {
    if (!schedule.isActive) return false;
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(
      schedule.startDate.year,
      schedule.startDate.month,
      schedule.startDate.day,
    );
    if (day.isBefore(start)) return false;

    if (schedule.endDate != null) {
      final end = DateTime(
        schedule.endDate!.year,
        schedule.endDate!.month,
        schedule.endDate!.day,
      );
      if (day.isAfter(end)) return false;
    }

    return switch (schedule.recurrence) {
      RecurrenceType.daily => true,
      RecurrenceType.everyNDays => _matchesEveryNDays(start, day, schedule.intervalDays),
      RecurrenceType.weekly => schedule.daysOfWeek.contains(day.weekday),
    };
  }

  static bool _matchesEveryNDays(DateTime start, DateTime day, int intervalDays) {
    final safeInterval = intervalDays < 2 ? 2 : intervalDays;
    final diffDays = day.difference(start).inDays;
    return diffDays >= 0 && diffDays % safeInterval == 0;
  }

  /// Generates [DoseEvent] entries for a rolling window starting at [fromUtc]
  /// for [windowDays] days (default: 14).
  ///
  /// When [existingEvents] is provided:
  /// - **Past events** (`scheduledAt < fromUtc`) are ALWAYS preserved untouched.
  /// - Future events that were already actioned (`taken`, `skipped`, `missed`)
  ///   are preserved.
  /// - Only unactioned future `pending` events for [schedule] are regenerated.
  static List<DoseEvent> regenerateRollingWindow({
    required Schedule schedule,
    required List<DoseEvent> existingEvents,
    DateTime? fromUtc,
    int windowDays = defaultWindowDays,
  }) {
    schedule.validate();
    final nowUtc = (fromUtc ?? DateTime.now().toUtc()).toUtc();
    final location = resolveLocation(schedule.timezone);
    final localStart = tz.TZDateTime.from(nowUtc, location);

    // 1. Preserve ALL past events across all schedules AND all events from other schedules.
    final kept = <String, DoseEvent>{};
    for (final ev in existingEvents) {
      final isOtherSchedule = ev.scheduleId != schedule.id;
      final isPast = ev.scheduledAt.isBefore(nowUtc);
      final isActioned = ev.status != DoseEventStatus.pending;
      if (isOtherSchedule || isPast || isActioned) {
        kept[ev.id] = ev;
      }
    }

    if (!schedule.isActive) {
      return kept.values.toList()
        ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    }

    // 2. Generate future pending events for the rolling 14-day window.
    for (var dayOffset = 0; dayOffset < windowDays; dayOffset++) {
      final localDate = DateTime(
        localStart.year,
        localStart.month,
        localStart.day + dayOffset,
      );
      if (!isScheduleActiveOnDate(schedule, localDate)) continue;

      for (final hhmm in schedule.times) {
        final scheduledUtc = localWallTimeToUtc(
          localDate: localDate,
          hhmm: hhmm,
          ianaTimezone: schedule.timezone,
        );
        if (scheduledUtc.isBefore(nowUtc)) continue;

        final id = DoseEvent.buildId(schedule.id, scheduledUtc);
        kept.putIfAbsent(
          id,
          () => DoseEvent(
            id: id,
            scheduleId: schedule.id,
            scheduledAt: scheduledUtc,
            status: DoseEventStatus.pending,
          ),
        );
      }
    }

    return kept.values.toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  /// Marks any `pending` [DoseEvent] past [gracePeriod] (default 120 min) as `missed`.
  static List<DoseEvent> evaluateMissedEvents({
    required List<DoseEvent> events,
    DateTime? nowUtc,
    Duration gracePeriod = defaultMissedGracePeriod,
  }) {
    final cutoff = (nowUtc ?? DateTime.now().toUtc()).toUtc().subtract(gracePeriod);
    return [
      for (final ev in events)
        if (ev.status == DoseEventStatus.pending && ev.scheduledAt.isBefore(cutoff))
          ev.copyWith(status: DoseEventStatus.missed)
        else
          ev,
    ];
  }
}
