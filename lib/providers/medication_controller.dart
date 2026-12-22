import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../repositories/local_medication_repository.dart';
import '../repositories/medication_repository.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/sync_coordinator.dart';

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
    MedicationRepository? repository,
    StorageService? storageService,
    NotificationService? notificationService,
    CloudSyncAdapter? cloudSyncAdapter,
  })  : _repository =
            repository ?? LocalMedicationRepository(storageService: storageService),
        _notifications = notificationService ?? NotificationService.instance,
        _cloudSync = cloudSyncAdapter ?? const UnconfiguredCloudSyncAdapter();

  final MedicationRepository _repository;
  final NotificationService _notifications;
  final CloudSyncAdapter _cloudSync;
  final Uuid _uuid = const Uuid();

  List<Medication> _medications = [];
  Map<String, DoseLog> _doseLogs = {};
  DateTime _selectedDate = _stripTime(DateTime.now());
  bool _isLoading = true;
  bool _hasChosenGuest = false;
  ThemeMode _themeMode = ThemeMode.dark;
  SyncState _syncState = SyncState.localOnly;

  List<Medication> get medications => List.unmodifiable(_medications);
  List<Medication> get activeMedications =>
      _medications.where((m) => m.isActive).toList();
  List<Medication> get lowStockMedications =>
      _medications.where((m) => m.isActive && m.isLowStock).toList();
  DateTime get selectedDate => _selectedDate;
  bool get isLoading => _isLoading;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode != ThemeMode.light;
  SyncState get syncState => _syncState;
  bool get isCloudConfigured => _cloudSync.isConfigured;
  String? get authUserId => _cloudSync.currentUserId;
  String? get authUserEmail => _cloudSync.currentUserEmail;
  bool get isAnonymousUser => _cloudSync.isAnonymousUser;
  String? _lastSyncError;
  String? get lastSyncError => _lastSyncError;
  bool get hasChosenGuest => _hasChosenGuest;
  bool get isSignedInWithAccount =>
      _cloudSync.isConfigured &&
      _cloudSync.currentUserId != null &&
      !_cloudSync.isAnonymousUser;

  /// True on first launch until the user signs in with Google/Email or taps Guest mode.
  bool get shouldShowAuthGate => !isSignedInWithAccount && !_hasChosenGuest;

  Future<void> continueAsGuest() async {
    _hasChosenGuest = true;
    await _repository.setChosenGuest(true);
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    _syncState = SyncState.syncing;
    _lastSyncError = null;
    notifyListeners();
    try {
      await _cloudSync.signInWithGoogle();
      _hasChosenGuest = false;
      await _repository.setChosenGuest(false);
      await pullFromCloud(merge: true);
      await syncNow();
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _syncState = SyncState.syncing;
    _lastSyncError = null;
    notifyListeners();
    try {
      await _cloudSync.signInWithEmail(email: email, password: password);
      _hasChosenGuest = false;
      await _repository.setChosenGuest(false);
      await pullFromCloud(merge: true);
      _syncState = SyncState.synced;
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> createOrLinkAccount({
    required String email,
    required String password,
  }) async {
    _syncState = SyncState.syncing;
    _lastSyncError = null;
    notifyListeners();
    try {
      await _cloudSync.linkEmailAccount(email: email, password: password);
      _hasChosenGuest = false;
      await _repository.setChosenGuest(false);
      await syncNow();
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _cloudSync.signOut();
    _hasChosenGuest = false;
    await _repository.setChosenGuest(false);
    _syncState = SyncState.localOnly;
    _lastSyncError = null;
    notifyListeners();
  }

  Future<void> syncNow() async {
    if (!_cloudSync.isConfigured) return;
    _syncState = SyncState.syncing;
    _lastSyncError = null;
    notifyListeners();
    try {
      await _cloudSync.pushSnapshot(
        medications: _medications,
        doseLogs: _doseLogs,
        themeMode: isDarkMode ? 'dark' : 'light',
      );
      _syncState = SyncState.synced;
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> pullFromCloud({bool merge = true}) async {
    if (!_cloudSync.isConfigured) return;
    await _repository.createSafetyBackup();
    final remote = await _cloudSync.pullSnapshot();
    if (merge) {
      final medMap = {for (final m in _medications) m.id: m};
      for (final m in remote.medications) {
        medMap[m.id] = m;
      }
      _medications = medMap.values.toList();
      _doseLogs.addAll(remote.doseLogs);
    } else {
      _medications = remote.medications;
      _doseLogs = remote.doseLogs;
    }
    await _repository.saveMedications(_medications);
    await _repository.saveDoseLogs(_doseLogs);
    for (final med in _medications) {
      if (med.isActive) {
        await _notifications.rescheduleForMedication(med);
      }
    }
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _repository.saveThemeMode(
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
      body: 'Custom alarm sound is ready!',
    );
  }

  Future<bool> scheduleTestAlarm({
    Duration delay = const Duration(seconds: 5),
  }) {
    return _notifications.scheduleTestAlarm(delay: delay);
  }

  Future<AlarmPermissionStatus> getAlarmPermissionStatus() {
    return _notifications.getPermissionStatus();
  }

  Future<int> getPendingAlarmCount() {
    return _notifications.getPendingAlarmCount();
  }

  static DateTime _stripTime(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _notifications.initialize();
    final initialized = await _repository.hasInitialized();
    _hasChosenGuest = await _repository.hasChosenGuest();
    final savedTheme = await _repository.loadThemeMode();
    if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    }
    _medications = await _repository.loadMedications();
    _doseLogs = await _repository.loadDoseLogs();

    if (!initialized) {
      // Production launches start clean with zero auto-seeded sample data.
      // Existing records are never overwritten or deleted.
      await _repository.markInitialized();
    }

    for (final med in _medications) {
      if (med.isActive) {
        await _notifications.rescheduleForMedication(med);
      }
    }

    _syncState = _cloudSync.isConfigured ? SyncState.synced : SyncState.localOnly;
    _isLoading = false;
    notifyListeners();
  }

  /// Non-destructively inspects current stored records.
  Future<StorageInspection> inspectStorage() => _repository.inspectRecords();

  /// Exports a versioned JSON backup of all user medications, logs, and preferences.
  Future<String> exportBackup() => _repository.exportBackupJson();

  /// Safely restores or merges a JSON backup (creates a local safety backup first).
  Future<void> importBackup(String rawJson, {bool merge = true}) async {
    await _repository.importBackupJson(rawJson, merge: merge);
    await _reloadFromRepository();
  }

  /// Rolls back to the most recent safety snapshot captured before an import.
  Future<bool> restoreFromSafetyBackup() async {
    final restored = await _repository.restoreSafetyBackup();
    if (restored) {
      await _reloadFromRepository();
    }
    return restored;
  }

  Future<void> _reloadFromRepository() async {
    _medications = await _repository.loadMedications();
    _doseLogs = await _repository.loadDoseLogs();
    final savedTheme = await _repository.loadThemeMode();
    if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    }
    for (final med in _medications) {
      if (med.isActive) {
        await _notifications.rescheduleForMedication(med);
      }
    }
    notifyListeners();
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
    await _repository.saveMedications(_medications);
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
    await _repository.saveMedications(_medications);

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
    await _repository.saveMedications(_medications);
    await _repository.saveDoseLogs(_doseLogs);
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
        await _repository.saveMedications(_medications);
      }
    }

    if (newStatus == DoseStatus.snoozed) {
      await _notifications.scheduleSnooze(
        medication: dose.medication,
        snoozeUntil: now.add(snoozeDuration),
      );
    }

    await _repository.saveDoseLogs(_doseLogs);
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
