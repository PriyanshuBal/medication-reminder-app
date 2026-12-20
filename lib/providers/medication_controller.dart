import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';

class DayAdherenceSummary {
  const DayAdherenceSummary({
    required this.date,
    required this.totalScheduled,
    required this.takenCount,
    required this.skippedCount,
  });

  final DateTime date;
  final int totalScheduled;
  final int takenCount;
  final int skippedCount;

  double get rate => totalScheduled == 0 ? 0.0 : takenCount / totalScheduled;
  bool get hasDoses => totalScheduled > 0;
  bool get isPerfect => totalScheduled > 0 && takenCount == totalScheduled;
}

class MedicationController extends ChangeNotifier {
  MedicationController({
    StorageService? storageService,
    NotificationService? notificationService,
  })  : _storage = storageService ?? StorageService(),
        _notifications = notificationService ?? NotificationService.instance;

  final StorageService _storage;
  final NotificationService _notifications;
  final Uuid _uuid = const Uuid();

  List<Medication> _medications = [];
  Map<String, DoseLog> _doseLogs = {};
  DateTime _selectedDate = _stripTime(DateTime.now());
  bool _isLoading = true;
  ThemeMode _themeMode = ThemeMode.dark;

  List<Medication> get medications => List.unmodifiable(_medications);
  List<Medication> get activeMedications =>
      _medications.where((m) => m.isActive).toList();
  List<Medication> get lowStockMedications =>
      _medications.where((m) => m.isActive && m.isLowStock).toList();
  DateTime get selectedDate => _selectedDate;
  bool get isLoading => _isLoading;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode != ThemeMode.light;

  Future<void> toggleThemeMode() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _storage.saveThemeMode(
      _themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    notifyListeners();
  }
  bool get isWebNotificationsSupported =>
      _notifications.isWebNotificationsSupported;
  bool get isNotificationPermissionGranted =>
      _notifications.isWebPermissionGranted;

  Future<bool> requestNotificationPermission() async {
    final granted = await _notifications.requestPermissions();
    if (granted) {
      for (final med in _medications) {
        if (med.isActive) {
          await _notifications.rescheduleForMedication(med);
        }
      }
    }
    notifyListeners();
    return granted;
  }

  Future<bool> sendTestNotification() async {
    return _notifications.showImmediateNotification(
      id: 999999,
      title: 'Medication Reminder',
      body: 'Browser notifications are working! Keep this tab open for reminders.',
    );
  }

  static DateTime _stripTime(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _notifications.initialize();
    final initialized = await _storage.hasInitialized();
    final savedTheme = await _storage.loadThemeMode();
    if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    }
    _medications = await _storage.loadMedications();
    _doseLogs = await _storage.loadDoseLogs();

    if (!initialized) {
      _seedSampleData();
      await _storage.saveMedications(_medications);
      await _storage.saveDoseLogs(_doseLogs);
      await _storage.markInitialized();
    }

    for (final med in _medications) {
      if (med.isActive) {
        await _notifications.rescheduleForMedication(med);
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  void _seedSampleData() {
    final now = DateTime.now();
    final startDate = _stripTime(now).subtract(const Duration(days: 6));

    final vitaminD = Medication(
      id: _uuid.v4(),
      name: 'Vitamin D3',
      dosage: '1000',
      unit: 'IU',
      form: MedicationForm.capsule,
      instructions: 'Take with breakfast',
      colorValue: 0xFFD97706,
      stockCount: 24,
      lowStockThreshold: 7,
      scheduleTimes: const [DoseTime(hour: 8, minute: 0)],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Daily bone & immune support',
      createdAt: startDate,
    );

    final lisinopril = Medication(
      id: _uuid.v4(),
      name: 'Lisinopril',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      instructions: 'Take with a full glass of water',
      colorValue: 0xFF0D7C66,
      stockCount: 18,
      lowStockThreshold: 7,
      scheduleTimes: const [
        DoseTime(hour: 8, minute: 30),
        DoseTime(hour: 20, minute: 30),
      ],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Blood pressure maintenance',
      createdAt: startDate,
    );

    final omega3 = Medication(
      id: _uuid.v4(),
      name: 'Omega-3 Fish Oil',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.capsule,
      instructions: 'Take after lunch',
      colorValue: 0xFF2B6CB0,
      stockCount: 5,
      lowStockThreshold: 7,
      scheduleTimes: const [DoseTime(hour: 13, minute: 30)],
      daysOfWeek: const [],
      isActive: true,
      notes: 'Low stock example — time to refill soon',
      createdAt: startDate,
    );

    _medications = [vitaminD, lisinopril, omega3];

    // Seed realistic adherence logs for the past 6 days so History & streaks feel alive immediately.
    for (var dayOffset = 6; dayOffset >= 1; dayOffset--) {
      final date = _stripTime(now).subtract(Duration(days: dayOffset));
      for (final med in _medications) {
        for (final time in med.scheduleTimes) {
          final scheduled = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
          final id = DoseLog.buildId(med.id, scheduled);
          final skippedExample = dayOffset == 5 &&
              med.id == omega3.id &&
              time.hour == 13;
          _doseLogs[id] = DoseLog(
            id: id,
            medicationId: med.id,
            scheduledDateTime: scheduled,
            status: skippedExample ? DoseStatus.skipped : DoseStatus.taken,
            actionDateTime: scheduled.add(const Duration(minutes: 6)),
          );
        }
      }
    }
  }

  void selectDate(DateTime date) {
    _selectedDate = _stripTime(date);
    notifyListeners();
  }

  List<ScheduledDose> getDosesForDate(DateTime date) {
    final day = _stripTime(date);
    final doses = <ScheduledDose>[];

    for (final med in _medications) {
      if (!med.isScheduledOn(day)) continue;
      for (final time in med.scheduleTimes) {
        final scheduled = DateTime(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        );
        final id = DoseLog.buildId(med.id, scheduled);
        doses.add(
          ScheduledDose(
            medication: med,
            doseTime: time,
            scheduledDateTime: scheduled,
            log: _doseLogs[id],
          ),
        );
      }
    }

    doses.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return doses;
  }

  Future<void> addMedication(Medication medication) async {
    final med = medication.copyWith(id: _uuid.v4());
    _medications = [..._medications, med];
    await _storage.saveMedications(_medications);
    if (med.isActive) {
      await _notifications.rescheduleForMedication(med);
    }
    notifyListeners();
  }

  Future<void> updateMedication(Medication updated) async {
    final oldIndex = _medications.indexWhere((m) => m.id == updated.id);
    if (oldIndex == -1) return;
    final oldMed = _medications[oldIndex];
    await _notifications.cancelForMedication(oldMed);

    final nextList = [..._medications];
    nextList[oldIndex] = updated;
    _medications = nextList;
    await _storage.saveMedications(_medications);

    if (updated.isActive) {
      await _notifications.rescheduleForMedication(updated);
    }
    notifyListeners();
  }

  Future<void> deleteMedication(String id) async {
    final med = _medications.where((m) => m.id == id).firstOrNull;
    if (med == null) return;
    await _notifications.cancelForMedication(med);
    _medications = _medications.where((m) => m.id != id).toList();
    _doseLogs.removeWhere((_, log) => log.medicationId == id);
    await _storage.saveMedications(_medications);
    await _storage.saveDoseLogs(_doseLogs);
    notifyListeners();
  }

  Future<void> toggleMedicationActive(String id) async {
    final index = _medications.indexWhere((m) => m.id == id);
    if (index == -1) return;
    final updated = _medications[index].copyWith(
      isActive: !_medications[index].isActive,
    );
    await updateMedication(updated);
  }

  Future<void> refillStock(String id, int addAmount) async {
    final index = _medications.indexWhere((m) => m.id == id);
    if (index == -1 || addAmount <= 0) return;
    final current = _medications[index];
    final updated = current.copyWith(stockCount: current.stockCount + addAmount);
    await updateMedication(updated);
  }

  Future<void> logDoseStatus(
    ScheduledDose dose,
    DoseStatus newStatus, {
    Duration snoozeDuration = const Duration(minutes: 15),
  }) async {
    final previousStatus = dose.status;
    final now = DateTime.now();

    if (newStatus == DoseStatus.pending) {
      _doseLogs.remove(dose.id);
    } else {
      _doseLogs[dose.id] = DoseLog(
        id: dose.id,
        medicationId: dose.medication.id,
        scheduledDateTime: dose.scheduledDateTime,
        status: newStatus,
        actionDateTime: now,
        snoozedUntil:
            newStatus == DoseStatus.snoozed ? now.add(snoozeDuration) : null,
      );
    }

    // Keep stock count accurate when marking/unmarking Taken.
    final medIndex = _medications.indexWhere((m) => m.id == dose.medication.id);
    if (medIndex != -1) {
      final med = _medications[medIndex];
      var nextStock = med.stockCount;
      if (previousStatus != DoseStatus.taken && newStatus == DoseStatus.taken) {
        nextStock = (nextStock - 1).clamp(0, 99999);
      } else if (previousStatus == DoseStatus.taken &&
          newStatus != DoseStatus.taken) {
        nextStock = nextStock + 1;
      }
      if (nextStock != med.stockCount) {
        final nextList = [..._medications];
        nextList[medIndex] = med.copyWith(stockCount: nextStock);
        _medications = nextList;
        await _storage.saveMedications(_medications);
      }
    }

    if (newStatus == DoseStatus.snoozed) {
      await _notifications.scheduleSnooze(
        medication: dose.medication,
        snoozeUntil: now.add(snoozeDuration),
      );
    }

    await _storage.saveDoseLogs(_doseLogs);
    notifyListeners();
  }

  DayAdherenceSummary getSummaryForDate(DateTime date) {
    final doses = getDosesForDate(date);
    final taken = doses.where((d) => d.status == DoseStatus.taken).length;
    final skipped = doses.where((d) => d.status == DoseStatus.skipped).length;
    return DayAdherenceSummary(
      date: _stripTime(date),
      totalScheduled: doses.length,
      takenCount: taken,
      skippedCount: skipped,
    );
  }

  int get totalTakenCount =>
      _doseLogs.values.where((l) => l.status == DoseStatus.taken).length;

  /// Overall adherence across the last [days] days (including today only if doses are logged/past).
  double getAdherenceRate({int days = 30}) {
    final today = _stripTime(DateTime.now());
    var totalScheduled = 0;
    var totalTaken = 0;

    for (var i = 0; i < days; i++) {
      final date = today.subtract(Duration(days: i));
      final summary = getSummaryForDate(date);
      if (!summary.hasDoses) continue;
      if (i == 0 && summary.takenCount == 0 && summary.skippedCount == 0) {
        continue;
      }
      totalScheduled += summary.totalScheduled;
      totalTaken += summary.takenCount;
    }

    if (totalScheduled == 0) return 0.0;
    return totalTaken / totalScheduled;
  }

  int get currentStreak {
    final today = _stripTime(DateTime.now());
    var streak = 0;

    for (var i = 0; i < 365; i++) {
      final date = today.subtract(Duration(days: i));
      final summary = getSummaryForDate(date);
      if (!summary.hasDoses) {
        if (i == 0) continue;
        break;
      }
      if (summary.isPerfect) {
        streak++;
      } else if (i == 0 && summary.takenCount < summary.totalScheduled) {
        // Don't break the streak while today is still in progress.
        continue;
      } else {
        break;
      }
    }
    return streak;
  }

  int get bestStreak {
    final today = _stripTime(DateTime.now());
    var best = 0;
    var running = 0;

    for (var i = 180; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      final summary = getSummaryForDate(date);
      if (!summary.hasDoses) continue;
      if (summary.isPerfect) {
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
    }
    return best;
  }
}
