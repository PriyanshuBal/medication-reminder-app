import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/audit_event.dart';
import '../models/dose_event.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/schedule.dart';
import '../models/share_grant.dart';
import '../repositories/local_medication_repository.dart';
import '../repositories/medication_repository.dart';
import '../services/notification_service.dart';
import '../services/pdf_export_service.dart';
import '../services/schedule_engine.dart';
import '../services/sharing_service.dart';
import '../services/storage_service.dart';
import '../services/sync_coordinator.dart';
import '../services/telemetry_service.dart';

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
  final PdfExportService _pdfExportService = PdfExportService();
  final SharingService _sharingService = SharingService();
  final Uuid _uuid = const Uuid();

  List<Medication> _medications = [];
  Map<String, DoseLog> _doseLogs = {};
  List<Schedule> _schedules = [];
  List<DoseEvent> _doseEvents = [];
  List<AuditEvent> _auditEvents = [];
  List<ShareGrant> _shareGrants = [];
  List<ConsentRecord> _consentRecords = [];
  DateTime _selectedDate = _stripTime(DateTime.now());
  bool _isLoading = true;
  bool _hasChosenGuest = false;
  ThemeMode _themeMode = ThemeMode.dark;
  SyncState _syncState = SyncState.localOnly;
  StreamSubscription<
      ({List<Medication> medications, Map<String, DoseLog> doseLogs})>?
      _realtimeSub;
  bool _applyingRemoteSnapshot = false;

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  void _stopRealtimeSync() {
    _realtimeSub?.cancel();
    _realtimeSub = null;
  }

  void _startRealtimeSync() {
    _stopRealtimeSync();
    if (!isSignedInWithAccount) return;

    _realtimeSub = _cloudSync.watchSnapshot().listen(
      (remote) async {
        if (_applyingRemoteSnapshot) return;
        _applyingRemoteSnapshot = true;
        try {
          // Mirror authoritative Firestore state so adds, edits, deletes,
          // and dose-log UNDOs reflect instantaneously across all devices.
          final previousMeds = _medications;
          _medications = remote.medications;
          _doseLogs = Map<String, DoseLog>.from(remote.doseLogs);
          await _repository.saveMedications(_medications);
          await _repository.saveDoseLogs(_doseLogs);

          // Cancel alarms for removed meds & reschedule active meds.
          final remoteIds = _medications.map((m) => m.id).toSet();
          for (final oldMed in previousMeds) {
            if (!remoteIds.contains(oldMed.id)) {
              await _notifications.cancelForMedication(oldMed);
            }
          }
          for (final med in _medications) {
            if (med.isActive) {
              await _notifications.rescheduleForMedication(med);
            } else {
              await _notifications.cancelForMedication(med);
            }
          }
          _syncState = SyncState.synced;
          notifyListeners();
        } catch (e) {
          debugPrint('Realtime merge failed: $e');
        } finally {
          _applyingRemoteSnapshot = false;
        }
      },
      onError: (Object e) {
        debugPrint('Realtime sync error: $e');
        _syncState = SyncState.error;
        _lastSyncError = e.toString();
        notifyListeners();
      },
    );
  }

  /// Triggered by pull-to-refresh on Today, Medications, and History screens.
  /// Pushes local edits, pulls latest authoritative state, and refreshes alarms.
  Future<void> fullSync() async {
    if (!isSignedInWithAccount) {
      notifyListeners();
      return;
    }
    _syncState = SyncState.syncing;
    _lastSyncError = null;
    notifyListeners();
    try {
      await _cloudSync.pushSnapshot(
        medications: _medications,
        doseLogs: _doseLogs,
        themeMode: isDarkMode ? 'dark' : 'light',
      );
      await pullFromCloud(merge: false);
      _syncState = SyncState.synced;
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  List<Medication> get medications => List.unmodifiable(_medications);
  List<Schedule> get schedules => List.unmodifiable(_schedules);
  List<DoseEvent> get doseEvents => List.unmodifiable(_doseEvents);
  List<AuditEvent> get auditEvents => List.unmodifiable(_auditEvents);
  List<ShareGrant> get shareGrants => List.unmodifiable(_shareGrants);
  List<ConsentRecord> get consentRecords => List.unmodifiable(_consentRecords);
  String get effectiveOwnerId => authUserId ?? 'local_owner';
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
      _startRealtimeSync();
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
      _startRealtimeSync();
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
      _startRealtimeSync();
    } catch (e) {
      _syncState = SyncState.error;
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _stopRealtimeSync();
    // Cancel all local alarms belonging to the signing-out user.
    for (final med in _medications) {
      await _notifications.cancelForMedication(med);
    }
    await _cloudSync.signOut();

    // Immediately wipe all in-memory and cached user data so nothing from the
    // previous session remains visible after logout.
    _medications = [];
    _doseLogs = {};
    _schedules = [];
    _doseEvents = [];
    _auditEvents = [];
    _shareGrants = [];
    _consentRecords = [];
    await _repository.saveMedications(const []);
    await _repository.saveDoseLogs(const {});
    await _repository.saveSchedules(const []);
    await _repository.saveDoseEvents(const []);
    await _repository.saveAuditEvents(const []);
    await _repository.saveShareGrants(const []);
    await _repository.saveConsentRecords(const []);
    await _repository.purgeCaregiverCache();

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

    // Non-destructive v1 -> v2 migration (captures safety backup first).
    await _repository.runMigrationsIfNeeded(
      defaultTimezone: _localIanaTimezone(),
    );

    _medications = await _repository.loadMedications();
    final loadedLogs = await _repository.loadDoseLogs();
    // Normalize any persisted dose log keys to local wall-clock YYYY-MM-DD_HH:mm
    // so previously taken doses always match and never falsely display OVERDUE.
    _doseLogs = {
      for (final log in loadedLogs.values)
        DoseLog.buildId(log.medicationId, log.scheduledDateTime.toLocal()):
            log,
    };
    _schedules = await _repository.loadSchedules();
    _auditEvents = await _repository.loadAuditEvents();
    _shareGrants = await _repository.loadShareGrants();
    _consentRecords = await _repository.loadConsentRecords();
    if (_shareGrants.any((g) => g.status == ShareStatus.revoked)) {
      await _repository.purgeCaregiverCache();
    }
    _doseEvents = ScheduleEngine.evaluateMissedEvents(
      events: await _repository.loadDoseEvents(),
    );
    for (final s in _schedules) {
      if (s.isActive) {
        _doseEvents = ScheduleEngine.regenerateRollingWindow(
          schedule: s,
          existingEvents: _doseEvents,
        );
      }
    }
    if (_doseEvents.isNotEmpty) {
      await _repository.saveDoseEvents(_doseEvents);
    }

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
    if (isSignedInWithAccount) {
      try {
        await pullFromCloud(merge: true);
      } catch (e) {
        debugPrint('Initial cloud pull skipped: $e');
      }
      _startRealtimeSync();
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Computes adherence summary for a date range and generates an on-device PDF.
  /// Records a privacy-safe [AuditEvent] (timestamp + range only, no med data).
  Future<Uint8List> generateSchedulePdf({
    required ExportRange range,
    String? patientDisplayName,
    DateTime? generatedAt,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final adherence = _computePdfAdherence(range, now);
    final offset = now.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absMins = offset.inMinutes.abs();
    final tzLabel =
        'UTC$sign${(absMins ~/ 60).toString().padLeft(2, '0')}:${(absMins % 60).toString().padLeft(2, '0')}';

    final bytes = await _pdfExportService.buildSchedulePdf(
      medications: _medications,
      range: range,
      adherence: adherence,
      patientDisplayName: patientDisplayName,
      timezoneLabel: tzLabel,
      generatedAt: now,
    );

    final audit = AuditEvent(
      id: _uuid.v4(),
      action: 'pdf_export',
      timestampUtc: now.toUtc(),
      rangeKey: range.key,
    );
    _auditEvents = [..._auditEvents, audit];
    await _repository.saveAuditEvents(_auditEvents);
    unawaited(TelemetryService.instance.logEvent('pdf_exported'));
    notifyListeners();
    return bytes;
  }

  PdfAdherenceSummary _computePdfAdherence(ExportRange range, DateTime now) {
    if (range == ExportRange.activeOnly) {
      return const PdfAdherenceSummary(
        takenCount: 0,
        skippedCount: 0,
        missedCount: 0,
      );
    }
    final today = _stripTime(now);
    var taken = 0;
    var skipped = 0;
    var missed = 0;

    for (var i = 0; i < range.days; i++) {
      final date = today.subtract(Duration(days: i));
      final summary = getSummaryForDate(date);
      taken += summary.takenCount;
      skipped += summary.skippedCount;
      final remaining =
          (summary.totalScheduled - summary.takenCount - summary.skippedCount)
              .clamp(0, summary.totalScheduled);
      if (i > 0) {
        missed += remaining;
      }
    }

    return PdfAdherenceSummary(
      takenCount: taken,
      skippedCount: skipped,
      missedCount: missed,
    );
  }

  /// Creates an explicit caregiver invitation grant and returns the single-use
  /// token (valid for 72 hours). Sharing is strictly off by default.
  /// When Firebase is connected, also publishes the invite to Firestore so a
  /// second phone can redeem it with the code.
  Future<({ShareGrant grant, String oneTimeToken})> createShareGrant({
    required String caregiverContact,
    required ShareScope scope,
    bool includeMedNameInAlerts = false,
  }) async {
    final created = _sharingService.createGrant(
      ownerId: effectiveOwnerId,
      caregiverContact: caregiverContact,
      scope: scope,
      includeMedNameInAlerts: includeMedNameInAlerts,
    );
    _shareGrants = [..._shareGrants, created.grant];
    _consentRecords = [..._consentRecords, created.consent];
    await _repository.saveShareGrants(_shareGrants);
    await _repository.saveConsentRecords(_consentRecords);
    if (_cloudSync.isConfigured) {
      try {
        await _cloudSync.publishShareGrant(
          grant: created.grant,
          consent: created.consent,
        );
      } catch (e) {
        debugPrint('Remote invite publish skipped: $e');
      }
    }
    unawaited(TelemetryService.instance.logEvent('caregiver_invite_created'));
    notifyListeners();
    return (grant: created.grant, oneTimeToken: created.oneTimeToken);
  }

  /// Redeems a single-use 72-hour invite code on the caregiver's device.
  Future<ShareGrant> acceptShareInvite({required String oneTimeToken}) async {
    final trimmed = oneTimeToken.trim();
    if (trimmed.isEmpty) {
      throw const ShareAuthorizationException(
        'Enter the invite code shared by the medication owner.',
        statusCode: 400,
      );
    }

    ShareGrant activated;
    if (_cloudSync.isConfigured) {
      activated = await _cloudSync.redeemShareInvite(oneTimeToken: trimmed);
    } else {
      // Offline / local fallback for single-device testing.
      final idx = _shareGrants.indexWhere(
        (g) =>
            g.status == ShareStatus.invited &&
            g.inviteTokenHash == SharingService.hashToken(trimmed),
      );
      if (idx == -1) {
        throw const ShareAuthorizationException(
          'Invite code not found locally. Sign in with Firebase to redeem invites from another phone.',
          statusCode: 404,
        );
      }
      activated = _sharingService.acceptInvitation(
        grant: _shareGrants[idx],
        caregiverId: 'caregiver_$effectiveOwnerId',
        oneTimeToken: trimmed,
      );
      final next = [..._shareGrants];
      next[idx] = activated;
      _shareGrants = next;
      await _repository.saveShareGrants(_shareGrants);
    }

    unawaited(TelemetryService.instance.logEvent('caregiver_invite_accepted'));
    notifyListeners();
    return activated;
  }

  Future<List<ShareGrant>> fetchCaregiverGrants() async {
    if (_cloudSync.isConfigured) {
      try {
        return await _cloudSync.fetchCaregiverGrants();
      } catch (e) {
        debugPrint('Failed to fetch caregiver grants: $e');
      }
    }
    return _shareGrants
        .where(
          (g) =>
              g.status == ShareStatus.active &&
              (g.caregiverId == effectiveOwnerId ||
                  g.caregiverId == 'caregiver_$effectiveOwnerId'),
        )
        .toList();
  }

  Future<({List<Medication> medications, List<DoseLog> doseLogs})>
      fetchSharedDataForGrant(ShareGrant grant) async {
    if (grant.status == ShareStatus.revoked) {
      await _repository.purgeCaregiverCache();
      throw const ShareAuthorizationException(
        'Access revoked by the owner.',
        statusCode: 403,
      );
    }
    if (_cloudSync.isConfigured) {
      return _cloudSync.fetchSharedDataForGrant(grant);
    }
    // Local demo fallback honoring exact scope permissions.
    return (
      medications: grant.scope == ShareScope.viewSchedule ||
              (grant.scope == ShareScope.receiveMissedAlerts &&
                  grant.includeMedNameInAlerts)
          ? _medications
          : const <Medication>[],
      doseLogs: grant.scope == ShareScope.viewAdherence ||
              grant.scope == ShareScope.receiveMissedAlerts
          ? _doseLogs.values.toList()
          : const <DoseLog>[],
    );
  }

  /// Revokes a caregiver grant immediately, writes a [ConsentRecord], and
  /// purges any locally cached shared data.
  Future<void> revokeShareGrant(String grantId) async {
    final idx = _shareGrants.indexWhere((g) => g.id == grantId);
    if (idx == -1) return;
    final result = _sharingService.revokeGrant(
      grant: _shareGrants[idx],
      actorId: effectiveOwnerId,
    );
    final nextGrants = [..._shareGrants];
    nextGrants[idx] = result.grant;
    _shareGrants = nextGrants;
    _consentRecords = [..._consentRecords, result.consent];
    await _repository.saveShareGrants(_shareGrants);
    await _repository.saveConsentRecords(_consentRecords);
    await _repository.purgeCaregiverCache();
    if (_cloudSync.isConfigured) {
      try {
        await _cloudSync.revokeRemoteShareGrant(
          grant: result.grant,
          consent: result.consent,
        );
      } catch (e) {
        debugPrint('Remote grant revoke skipped: $e');
      }
    }
    notifyListeners();
  }

  /// Changes an active or invited grant's scope and records consent.
  Future<void> changeShareGrantScope({
    required String grantId,
    required ShareScope newScope,
    bool? includeMedNameInAlerts,
  }) async {
    final idx = _shareGrants.indexWhere((g) => g.id == grantId);
    if (idx == -1) return;
    final result = _sharingService.changeScope(
      grant: _shareGrants[idx],
      actorId: effectiveOwnerId,
      newScope: newScope,
      includeMedNameInAlerts: includeMedNameInAlerts,
    );
    final nextGrants = [..._shareGrants];
    nextGrants[idx] = result.grant;
    _shareGrants = nextGrants;
    _consentRecords = [..._consentRecords, result.consent];
    await _repository.saveShareGrants(_shareGrants);
    await _repository.saveConsentRecords(_consentRecords);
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
        var matchedLog = _doseLogs[id];
        if (matchedLog == null) {
          for (final log in _doseLogs.values) {
            final logLocal = log.scheduledDateTime.toLocal();
            if (log.medicationId == med.id &&
                logLocal.year == scheduled.year &&
                logLocal.month == scheduled.month &&
                logLocal.day == scheduled.day &&
                logLocal.hour == scheduled.hour &&
                logLocal.minute == scheduled.minute) {
              matchedLog = log;
              break;
            }
          }
        }
        doses.add(
          ScheduledDose(
            medication: med,
            doseTime: time,
            scheduledDateTime: scheduled,
            log: matchedLog,
          ),
        );
      }
    }

    doses.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return doses;
  }

  static String _localIanaTimezone() {
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    if (offsetMs == 19800000) return 'Asia/Kolkata';
    return 'UTC';
  }

  Schedule _scheduleFromMedication(Medication med) {
    return Schedule(
      id: 'sched_${med.id}',
      medicationId: med.id,
      startDate: med.startDate ?? med.createdAt,
      endDate: med.endDate,
      timezone: _localIanaTimezone(),
      recurrence: med.recurrence,
      intervalDays: med.intervalDays,
      daysOfWeek: med.daysOfWeek,
      times: med.scheduleTimes.map((t) => t.toKey()).toList(),
      mealRelation: med.mealRelation,
      notes: med.notes.length > 280 ? med.notes.substring(0, 280) : med.notes,
      isActive: med.isActive,
    );
  }

  Future<void> _syncScheduleForMedication(Medication med) async {
    final schedule = _scheduleFromMedication(med);
    schedule.validate();
    final nextSchedules = [..._schedules];
    final idx = nextSchedules.indexWhere((s) => s.medicationId == med.id);
    if (idx == -1) {
      nextSchedules.add(schedule);
    } else {
      nextSchedules[idx] = schedule;
    }
    _schedules = nextSchedules;
    _doseEvents = ScheduleEngine.regenerateRollingWindow(
      schedule: schedule,
      existingEvents: _doseEvents,
    );
    await _repository.saveSchedules(_schedules);
    await _repository.saveDoseEvents(_doseEvents);
  }

  Future<void> addMedication(Medication medication) async {
    final med = medication.copyWith(id: _uuid.v4(), ownerId: authUserId);
    _medications = [..._medications, med];
    await _repository.saveMedications(_medications);
    await _syncScheduleForMedication(med);
    if (med.isActive) {
      await _notifications.rescheduleForMedication(med);
    }
    unawaited(TelemetryService.instance.logEvent('medication_added'));
    notifyListeners();
    if (isSignedInWithAccount && !_applyingRemoteSnapshot) {
      unawaited(
        _cloudSync.upsertRemoteMedication(med).catchError((Object e) {
          debugPrint('Remote med upsert failed: $e');
        }),
      );
    }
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
    await _syncScheduleForMedication(updated);

    if (updated.isActive) {
      await _notifications.rescheduleForMedication(updated);
    }
    notifyListeners();
    if (isSignedInWithAccount && !_applyingRemoteSnapshot) {
      unawaited(
        _cloudSync.upsertRemoteMedication(updated).catchError((Object e) {
          debugPrint('Remote med update failed: $e');
        }),
      );
    }
  }

  Future<void> deleteMedication(String id) async {
    final med = _medications.where((m) => m.id == id).firstOrNull;
    if (med == null) return;
    await _notifications.cancelForMedication(med);
    _medications = _medications.where((m) => m.id != id).toList();
    _doseLogs.removeWhere((_, log) => log.medicationId == id);
    await _repository.saveMedications(_medications);
    await _repository.saveDoseLogs(_doseLogs);
    if (isSignedInWithAccount) {
      try {
        await _cloudSync.deleteRemoteMedication(id);
      } catch (e) {
        debugPrint('Remote delete skipped: $e');
      }
    }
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
    unawaited(TelemetryService.instance.logEvent('dose_logged'));
    notifyListeners();

    if (isSignedInWithAccount && !_applyingRemoteSnapshot) {
      if (newStatus == DoseStatus.pending) {
        unawaited(
          _cloudSync.deleteRemoteDoseLog(dose.id).catchError((Object e) {
            debugPrint('Remote dose undo delete failed: $e');
          }),
        );
      } else {
        final savedLog = _doseLogs[dose.id];
        if (savedLog != null) {
          unawaited(
            _cloudSync.upsertRemoteDoseLog(savedLog).catchError((Object e) {
              debugPrint('Remote dose upsert failed: $e');
            }),
          );
        }
      }
      if (medIndex != -1) {
        final updatedMed = _medications[medIndex];
        unawaited(
          _cloudSync.upsertRemoteMedication(updatedMed).catchError((Object e) {
            debugPrint('Remote stock update failed: $e');
          }),
        );
      }
    }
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
