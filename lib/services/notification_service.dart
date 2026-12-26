import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/medication.dart';
import '../models/schedule.dart';

class AlarmPermissionStatus {
  const AlarmPermissionStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsAllowed;
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// On Web, browsers throw UnsupportedError for `zonedSchedule()`.
  /// We keep active Dart Timers so scheduled reminders & snoozes fire in Chrome
  /// while the tab is open.
  final Map<String, List<Timer>> _webTimers = {};
  final List<Timer> _webSnoozeTimers = [];

  /// Invoked when the user taps a medication notification (passes `medication.id`).
  ValueChanged<String>? onNotificationTap;

  /// Invoked when the user taps the **TAKEN** action button on an alarm.
  ValueChanged<String>? onAlarmTakeAction;

  /// Invoked when the user taps the **SNOOZE 10M** action button on an alarm.
  ValueChanged<String>? onAlarmSnoozeAction;

  /// New channel ID so Android 8+ applies the alarm audio usage & custom sound
  /// instead of reusing an older cached notification channel.
  static const String _channelId = 'med_alarms_v2_channel';
  static const String _channelName = 'Medication Alarms';
  static const String _channelDescription =
      'High-priority ringing alarms with custom sound for scheduled medications.';

  static const String actionTakenId = 'action_taken';
  static const String actionSnoozeId = 'action_snooze';

  /// Android `Notification.FLAG_INSISTENT` (0x00000004) keeps looping the alarm
  /// sound until the user taps, dismisses, or selects an action.
  static const int _flagInsistent = 4;

  bool get isInitialized => _initialized;

  /// Whether the browser exposes the Web `Notification` API in the current context.
  bool get isWebNotificationsSupported {
    if (!kIsWeb) return false;
    try {
      return WebFlutterLocalNotificationsPlugin.isSupported;
    } catch (e) {
      debugPrint('Web Notification API check failed: $e');
      return false;
    }
  }

  /// Whether browser notification permission is currently granted on Web.
  bool get isWebPermissionGranted {
    if (!kIsWeb) return true;
    if (!isWebNotificationsSupported) return false;
    try {
      final webPlugin = _plugin.resolvePlatformSpecificImplementation<
          WebFlutterLocalNotificationsPlugin>();
      return webPlugin?.permissionStatus == WebNotificationPermission.granted;
    } catch (e) {
      debugPrint('Unable to read web notification permission: $e');
      return false;
    }
  }

  /// Configures `tz.local` from the device's real `DateTime.now().timeZoneOffset`
  /// using the location's **current** live offset at `nowUtc`, so scheduled
  /// wall-clock alarms match the phone's exact clock (never shifted early/late).
  void _configureLocalTimeZone({DateTime? nowOverride}) {
    tz.initializeTimeZones();
    final nowLocal = nowOverride ?? DateTime.now();
    final deviceOffsetMs = nowLocal.timeZoneOffset.inMilliseconds;
    if (deviceOffsetMs == 0) {
      tz.setLocalLocation(tz.UTC);
      return;
    }

    // Prefer exact known IST for +05:30 (19800000 ms).
    if (deviceOffsetMs == 19800000) {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      return;
    }

    final nowMs = nowLocal.toUtc().millisecondsSinceEpoch;
    tz.Location? bestMatch;
    tz.Location? fallbackMatch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      final liveOffsetMs = loc.timeZone(nowMs).offset.inMilliseconds;
      if (liveOffsetMs != deviceOffsetMs) continue;
      if (loc.name.contains('/') && !loc.name.startsWith('Etc/')) {
        bestMatch ??= loc;
        // Prefer a location without DST transitions if available.
        if (loc.transitionAt.isEmpty) {
          bestMatch = loc;
          break;
        }
      } else {
        fallbackMatch ??= loc;
      }
    }
    final chosen = bestMatch ?? fallbackMatch;
    if (chosen != null) {
      tz.setLocalLocation(chosen);
    }
  }

  /// Computes the exact next local wall-clock `TZDateTime` for a medication alarm
  /// preserving the exact user-selected `hour` and `minute` in `tz.local`.
  static tz.TZDateTime nextAlarmDateTime({
    required DoseTime time,
    int? weekday,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    var target = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (weekday != null) {
      while (target.weekday != weekday || !target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
    } else if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    return tz.TZDateTime(
      tz.local,
      target.year,
      target.month,
      target.day,
      target.hour,
      target.minute,
    );
  }

  /// Computes all upcoming local wall-clock alarm instants for [medication]
  /// across the next [horizonDays] days, strictly honoring `startDate`,
  /// `endDate`, `recurrence` (`daily`, `weekly`, `every_n_days`), and
  /// `daysOfWeek`.
  static List<({DateTime date, DoseTime time, tz.TZDateTime scheduled})>
      nextAlarmDateTimesForMedication({
    required Medication medication,
    int horizonDays = 14,
    DateTime? nowOverride,
  }) {
    if (!medication.isActive) return const [];
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final results =
        <({DateTime date, DoseTime time, tz.TZDateTime scheduled})>[];

    for (var offset = 0; offset <= horizonDays; offset++) {
      final day = today.add(Duration(days: offset));
      if (!medication.isScheduledOn(day)) continue;
      for (final time in medication.scheduleTimes) {
        final candidate =
            DateTime(day.year, day.month, day.day, time.hour, time.minute);
        if (!candidate.isAfter(now)) continue;
        results.add((
          date: day,
          time: time,
          scheduled: tz.TZDateTime(
            tz.local,
            candidate.year,
            candidate.month,
            candidate.day,
            candidate.hour,
            candidate.minute,
          ),
        ));
      }
    }
    return results;
  }

  /// Returns how many alarms are currently registered with Android's AlarmManager.
  Future<int> getPendingAlarmCount() async {
    if (kIsWeb || !_initialized) return 0;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return pending.length;
    } catch (e) {
      debugPrint('Failed to list pending alarms: $e');
      return 0;
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      _configureLocalTimeZone();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const linuxSettings =
          LinuxInitializationSettings(defaultActionName: 'Open');
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
      );

      final result = await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      await _requestNativePermissions();
      _initialized = result ?? true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    if (response.actionId == actionTakenId) {
      onAlarmTakeAction?.call(payload);
      return;
    }
    if (response.actionId == actionSnoozeId) {
      onAlarmSnoozeAction?.call(payload);
      return;
    }
    onNotificationTap?.call(payload);
  }

  Future<void> _requestNativePermissions() async {
    if (kIsWeb) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.requestExactAlarmsPermission();
        await androidPlugin?.requestFullScreenIntentPermission();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
  }

  /// Checks live Android/platform permission state for diagnostics UI.
  Future<AlarmPermissionStatus> getPermissionStatus() async {
    if (kIsWeb) {
      final granted = isWebPermissionGranted;
      return AlarmPermissionStatus(
        notificationsEnabled: granted,
        exactAlarmsAllowed: false,
      );
    }
    if (!_initialized) {
      return const AlarmPermissionStatus(
        notificationsEnabled: false,
        exactAlarmsAllowed: false,
      );
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final notif = await androidPlugin?.areNotificationsEnabled() ?? false;
        final exact =
            await androidPlugin?.canScheduleExactNotifications() ?? false;
        return AlarmPermissionStatus(
          notificationsEnabled: notif,
          exactAlarmsAllowed: exact,
        );
      }
    } catch (e) {
      debugPrint('Permission status check failed: $e');
    }
    return const AlarmPermissionStatus(
      notificationsEnabled: true,
      exactAlarmsAllowed: true,
    );
  }

  /// Must be called from a user gesture (button tap) on Chrome/Web.
  Future<bool> requestPermissions() async {
    if (!_initialized) {
      await initialize();
    }
    if (kIsWeb) {
      if (!isWebNotificationsSupported) return false;
      try {
        final webPlugin = _plugin.resolvePlatformSpecificImplementation<
            WebFlutterLocalNotificationsPlugin>();
        final granted = await webPlugin?.requestNotificationsPermission();
        return granted ?? false;
      } catch (e) {
        debugPrint('Web notification permission request failed: $e');
        return false;
      }
    }
    await _requestNativePermissions();
    final status = await getPermissionStatus();
    return status.notificationsEnabled;
  }

  NotificationDetails _alarmDetails({bool insistent = true}) {
    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('med_alarm'),
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 600, 300, 600, 300, 600]),
      fullScreenIntent: true,
      visibility: NotificationVisibility.public,
      autoCancel: true,
      additionalFlags: insistent ? Int32List.fromList([_flagInsistent]) : null,
      actions: const [
        AndroidNotificationAction(
          actionTakenId,
          'TAKEN',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          actionSnoozeId,
          'SNOOZE 10M',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );
    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      web: const WebNotificationDetails(),
    );
  }

  int _notificationId(String medicationId, DoseTime time, {int weekday = 0}) {
    final base = '${medicationId}_${time.toKey()}_$weekday'.hashCode;
    return base.abs() % 2147483647;
  }

  int _notificationIdForDate(
    String medicationId,
    DoseTime time,
    DateTime date,
  ) {
    final dateKey =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final base = '${medicationId}_${time.toKey()}_$dateKey'.hashCode;
    return base.abs() % 2147483647;
  }

  Future<bool> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return false;
    if (kIsWeb && !isWebPermissionGranted) {
      return false;
    }
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _alarmDetails(insistent: false),
        payload: payload,
      );
      return true;
    } catch (e) {
      debugPrint('Failed to show notification: $e');
      return false;
    }
  }

  /// Schedules a real ringing alarm 5 seconds in the future so the user can
  /// lock their Android screen and verify the custom sound, vibration, and
  /// wake-screen behavior end-to-end.
  Future<bool> scheduleTestAlarm({
    Duration delay = const Duration(seconds: 5),
  }) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return false;

    const testId = 999888;
    const title = 'Medication Alarm Test';
    const body = 'Your custom ringing alarm is active and working properly.';

    if (kIsWeb) {
      Timer(delay, () {
        showImmediateNotification(id: testId, title: title, body: body);
      });
      return isWebPermissionGranted;
    }

    try {
      final scheduleMode = await _androidScheduleMode();
      final scheduled = tz.TZDateTime.now(tz.local).add(delay);
      await _plugin.zonedSchedule(
        id: testId,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: _alarmDetails(insistent: true),
        androidScheduleMode: scheduleMode,
        payload: 'test_alarm',
      );
      return true;
    } catch (e) {
      debugPrint('Failed to schedule test alarm: $e');
      return false;
    }
  }

  DateTime? _nextOccurrence(Medication medication, DoseTime time) {
    final now = DateTime.now();
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        time.hour,
        time.minute,
      );
      if (!candidate.isAfter(now)) continue;
      if (medication.daysOfWeek.isEmpty ||
          medication.daysOfWeek.contains(candidate.weekday)) {
        return candidate;
      }
    }
    return null;
  }

  /// Formats a privacy-safe reminder body including the meal relation flag,
  /// e.g. `"Take Telma CT 40 (40 mg) after food."`.
  String _buildReminderBody(Medication medication) {
    final base = medication.mealRelation.formatReminderBody(
      medication.name,
      dosageLabel: medication.dosageLabel,
    );
    if (medication.instructions.isNotEmpty) {
      return '$base ${medication.instructions}';
    }
    return base;
  }

  /// Caregiver missed-dose alert body: sends NO medication name unless the
  /// owner explicitly opted into name inclusion.
  static String buildCaregiverMissedAlertBody({
    required bool includeMedicationName,
    String? medicationName,
  }) {
    if (includeMedicationName &&
        medicationName != null &&
        medicationName.trim().isNotEmpty) {
      return 'A scheduled dose ($medicationName) was missed.';
    }
    return 'A scheduled dose was missed.';
  }

  void _scheduleWebTimers(Medication medication) {
    _cancelWebTimers(medication.id);
    if (!medication.isActive) return;

    final timers = <Timer>[];
    for (final time in medication.scheduleTimes) {
      final next = _nextOccurrence(medication, time);
      if (next == null) continue;
      final delay = next.difference(DateTime.now());
      final timer = Timer(delay, () {
        showImmediateNotification(
          id: _notificationId(medication.id, time),
          title: 'Medication Reminder',
          body: _buildReminderBody(medication),
          payload: medication.id,
        );
        _scheduleWebTimers(medication);
      });
      timers.add(timer);
    }
    _webTimers[medication.id] = timers;
  }

  void _cancelWebTimers(String medicationId) {
    final timers = _webTimers.remove(medicationId);
    if (timers != null) {
      for (final timer in timers) {
        timer.cancel();
      }
    }
  }

  Future<AndroidScheduleMode> _androidScheduleMode() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await androidPlugin?.canScheduleExactNotifications();
      return (canExact ?? false)
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } catch (_) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  Future<void> rescheduleForMedication(Medication medication) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;
    // Re-sync local timezone before scheduling in case device timezone changed.
    _configureLocalTimeZone();
    await cancelForMedication(medication);
    if (!medication.isActive) return;

    if (kIsWeb) {
      _scheduleWebTimers(medication);
      return;
    }

    try {
      final scheduleMode = await _androidScheduleMode();
      final body = _buildReminderBody(medication);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final effectiveStart = medication.startDate ?? medication.createdAt;
      final startOnly = DateTime(
        effectiveStart.year,
        effectiveStart.month,
        effectiveStart.day,
      );
      final hasBoundedWindow =
          medication.endDate != null || startOnly.isAfter(today);

      if (medication.recurrence == RecurrenceType.everyNDays ||
          hasBoundedWindow) {
        final occurrences = nextAlarmDateTimesForMedication(
          medication: medication,
          horizonDays: 14,
          nowOverride: now,
        );
        for (final occ in occurrences) {
          await _plugin.zonedSchedule(
            id: _notificationIdForDate(medication.id, occ.time, occ.date),
            title: 'Medication Reminder',
            body: body,
            scheduledDate: occ.scheduled,
            notificationDetails: _alarmDetails(insistent: true),
            androidScheduleMode: scheduleMode,
            payload: medication.id,
          );
        }
        return;
      }

      for (final time in medication.scheduleTimes) {
        if (medication.recurrence == RecurrenceType.daily ||
            (medication.recurrence == RecurrenceType.weekly &&
                (medication.daysOfWeek.isEmpty ||
                    medication.daysOfWeek.length == 7))) {
          final scheduled = nextAlarmDateTime(time: time, nowOverride: now);
          // Privacy: never log medication names or scheduled times.
          await _plugin.zonedSchedule(
            id: _notificationId(medication.id, time),
            title: 'Medication Reminder',
            body: body,
            scheduledDate: scheduled,
            notificationDetails: _alarmDetails(insistent: true),
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: medication.id,
          );
        } else {
          for (final weekday in medication.daysOfWeek) {
            final scheduled = nextAlarmDateTime(
              time: time,
              weekday: weekday,
              nowOverride: now,
            );
            await _plugin.zonedSchedule(
              id: _notificationId(medication.id, time, weekday: weekday),
              title: 'Medication Reminder',
              body: body,
              scheduledDate: scheduled,
              notificationDetails: _alarmDetails(insistent: true),
              androidScheduleMode: scheduleMode,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
              payload: medication.id,
            );
          }
        }
      }
    } catch (_) {
      debugPrint('Failed to schedule medication alarm.');
    }
  }

  Future<void> cancelForMedication(Medication medication) async {
    _cancelWebTimers(medication.id);
    if (!_initialized || kIsWeb) return;
    try {
      final today = DateTime.now();
      final baseDay = DateTime(today.year, today.month, today.day);
      for (final time in medication.scheduleTimes) {
        await _plugin.cancel(id: _notificationId(medication.id, time));
        for (var weekday = 1; weekday <= 7; weekday++) {
          await _plugin.cancel(
            id: _notificationId(medication.id, time, weekday: weekday),
          );
        }
        for (var offset = -1; offset <= 30; offset++) {
          await _plugin.cancel(
            id: _notificationIdForDate(
              medication.id,
              time,
              baseDay.add(Duration(days: offset)),
            ),
          );
        }
      }
    } catch (_) {
      debugPrint('Failed to cancel medication alarm.');
    }
  }

  Future<void> scheduleSnooze({
    required Medication medication,
    required DateTime snoozeUntil,
  }) async {
    if (!_initialized) return;
    final id = ('snooze_${medication.id}_${snoozeUntil.millisecondsSinceEpoch}')
            .hashCode
            .abs() %
        2147483647;
    final title = 'Snoozed Reminder';
    final body = _buildReminderBody(medication);

    if (kIsWeb) {
      final delay = snoozeUntil.difference(DateTime.now());
      if (delay.isNegative) return;
      final timer = Timer(delay, () {
        showImmediateNotification(
          id: id,
          title: title,
          body: body,
          payload: medication.id,
        );
      });
      _webSnoozeTimers.add(timer);
      return;
    }

    try {
      final scheduleMode = await _androidScheduleMode();
      final scheduled = tz.TZDateTime.from(snoozeUntil, tz.local);
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: _alarmDetails(insistent: true),
        androidScheduleMode: scheduleMode,
        payload: medication.id,
      );
    } catch (_) {
      debugPrint('Failed to schedule snooze alarm.');
    }
  }
}
