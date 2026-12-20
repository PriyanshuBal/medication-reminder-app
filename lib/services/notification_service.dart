import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/medication.dart';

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

  static const String _channelId = 'med_reminders_channel';
  static const String _channelName = 'Medication Reminders';
  static const String _channelDescription =
      'Scheduled alarms and reminders to take your medications on time.';

  bool get isInitialized => _initialized;

  /// Whether the browser exposes the Web `Notification` API in the current context.
  /// Returns `false` in non-HTTPS / non-localhost origins or restricted webviews.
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

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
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
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onNotificationTap?.call(payload);
          }
        },
      );
      await _requestNativePermissions();
      _initialized = result ?? true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<void> _requestNativePermissions() async {
    if (kIsWeb) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.requestExactAlarmsPermission();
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

  /// Must be called from a user gesture (button tap) on Chrome/Web so the browser
  /// displays the permission prompt instead of silently blocking it.
  Future<bool> requestPermissions() async {
    if (!_initialized) {
      await initialize();
    }
    if (kIsWeb) {
      if (!isWebNotificationsSupported) {
        return false;
      }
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
    return true;
  }

  NotificationDetails _details() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      web: WebNotificationDetails(),
    );
  }

  int _notificationId(String medicationId, DoseTime time, {int weekday = 0}) {
    final base = '${medicationId}_${time.toKey()}_$weekday'.hashCode;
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
        notificationDetails: _details(),
        payload: payload,
      );
      return true;
    } catch (e) {
      debugPrint('Failed to show notification: $e');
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
          title: 'Time for ${medication.name}',
          body: '${medication.dosageLabel}'
              '${medication.instructions.isNotEmpty ? ' • ${medication.instructions}' : ''}',
          payload: medication.id,
        );
        // Schedule the next occurrence after firing.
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
    if (!_initialized) return;
    await cancelForMedication(medication);
    if (!medication.isActive) return;

    if (kIsWeb) {
      _scheduleWebTimers(medication);
      return;
    }

    try {
      final scheduleMode = await _androidScheduleMode();
      final now = tz.TZDateTime.now(tz.local);
      for (final time in medication.scheduleTimes) {
        if (medication.daysOfWeek.isEmpty ||
            medication.daysOfWeek.length == 7) {
          var scheduled = tz.TZDateTime(
            tz.local,
            now.year,
            now.month,
            now.day,
            time.hour,
            time.minute,
          );
          if (scheduled.isBefore(now)) {
            scheduled = scheduled.add(const Duration(days: 1));
          }
          await _plugin.zonedSchedule(
            id: _notificationId(medication.id, time),
            title: 'Time for ${medication.name}',
            body: '${medication.dosageLabel}'
                '${medication.instructions.isNotEmpty ? ' • ${medication.instructions}' : ''}',
            scheduledDate: scheduled,
            notificationDetails: _details(),
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: medication.id,
          );
        } else {
          for (final weekday in medication.daysOfWeek) {
            var scheduled = tz.TZDateTime(
              tz.local,
              now.year,
              now.month,
              now.day,
              time.hour,
              time.minute,
            );
            while (scheduled.weekday != weekday || scheduled.isBefore(now)) {
              scheduled = scheduled.add(const Duration(days: 1));
            }
            await _plugin.zonedSchedule(
              id: _notificationId(medication.id, time, weekday: weekday),
              title: 'Time for ${medication.name}',
              body: '${medication.dosageLabel}'
                  '${medication.instructions.isNotEmpty ? ' • ${medication.instructions}' : ''}',
              scheduledDate: scheduled,
              notificationDetails: _details(),
              androidScheduleMode: scheduleMode,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
              payload: medication.id,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to schedule notifications for ${medication.name}: $e');
    }
  }

  Future<void> cancelForMedication(Medication medication) async {
    _cancelWebTimers(medication.id);
    if (!_initialized || kIsWeb) return;
    try {
      for (final time in medication.scheduleTimes) {
        await _plugin.cancel(id: _notificationId(medication.id, time));
        for (var weekday = 1; weekday <= 7; weekday++) {
          await _plugin.cancel(
            id: _notificationId(medication.id, time, weekday: weekday),
          );
        }
      }
    } catch (e) {
      debugPrint('Failed to cancel notifications for ${medication.name}: $e');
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
    final title = 'Snoozed Reminder: ${medication.name}';
    final body = '${medication.dosageLabel}'
        '${medication.instructions.isNotEmpty ? ' • ${medication.instructions}' : ''}';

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
        notificationDetails: _details(),
        androidScheduleMode: scheduleMode,
        payload: medication.id,
      );
    } catch (e) {
      debugPrint('Failed to schedule snooze for ${medication.name}: $e');
    }
  }
}
