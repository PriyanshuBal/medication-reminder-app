import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audit_event.dart';
import '../models/dose_event.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/schedule.dart';
import '../models/share_grant.dart';

/// Read-only inspection summary of currently persisted records.
class StorageInspection {
  const StorageInspection({
    required this.schemaVersion,
    required this.medicationCount,
    required this.doseLogCount,
    required this.hasSafetyBackup,
    this.lastBackupAt,
  });

  final int schemaVersion;
  final int medicationCount;
  final int doseLogCount;
  final bool hasSafetyBackup;
  final DateTime? lastBackupAt;
}

class StorageService {
  static const int currentSchemaVersion = 2;

  static const String _medicationsKey = 'medications_v1';
  static const String _doseLogsKey = 'dose_logs_v1';
  static const String _schedulesKey = 'schedules_v2';
  static const String _doseEventsKey = 'dose_events_v2';
  static const String _auditEventsKey = 'audit_events_v2';
  static const String _shareGrantsKey = 'share_grants_v2';
  static const String _consentRecordsKey = 'consent_records_v2';
  static const String _caregiverCacheKey = 'caregiver_cache_v2';
  static const String _initializedKey = 'has_initialized_v1';
  static const String _themeModeKey = 'theme_mode_v1';
  static const String _guestModeKey = 'has_chosen_guest_v1';
  static const String _schemaVersionKey = 'schema_version_v1';

  Future<bool> hasChosenGuest() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_guestModeKey) ?? false;
  }

  Future<void> setChosenGuest(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestModeKey, value);
  }
  static const String _safetyBackupKey = 'safety_backup_v1';
  static const String _safetyBackupTimeKey = 'safety_backup_at_v1';

  Future<bool> hasInitialized() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_initializedKey) ?? false;
  }

  Future<void> markInitialized() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_initializedKey, true);
    await prefs.setInt(_schemaVersionKey, currentSchemaVersion);
  }

  Future<String?> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeModeKey);
  }

  Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode);
  }

  Future<List<Medication>> loadMedications() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_medicationsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => Medication.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveMedications(List<Medication> medications) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(medications.map((m) => m.toJson()).toList());
    await prefs.setString(_medicationsKey, encoded);
  }

  Future<Map<String, DoseLog>> loadDoseLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_doseLogsKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as List<dynamic>;
    final map = <String, DoseLog>{};
    for (final item in decoded) {
      final log = DoseLog.fromJson(Map<String, dynamic>.from(item as Map));
      map[log.id] = log;
    }
    return map;
  }

  Future<void> saveDoseLogs(Map<String, DoseLog> logs) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(logs.values.map((l) => l.toJson()).toList());
    await prefs.setString(_doseLogsKey, encoded);
  }

  Future<List<Schedule>> loadSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_schedulesKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => Schedule.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveSchedules(List<Schedule> schedules) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(schedules.map((s) => s.toJson()).toList());
    await prefs.setString(_schedulesKey, encoded);
  }

  Future<List<DoseEvent>> loadDoseEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_doseEventsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => DoseEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveDoseEvents(List<DoseEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(events.map((e) => e.toJson()).toList());
    await prefs.setString(_doseEventsKey, encoded);
  }

  Future<List<AuditEvent>> loadAuditEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_auditEventsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => AuditEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveAuditEvents(List<AuditEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(events.map((e) => e.toJson()).toList());
    await prefs.setString(_auditEventsKey, encoded);
  }

  Future<List<ShareGrant>> loadShareGrants() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_shareGrantsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => ShareGrant.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveShareGrants(List<ShareGrant> grants) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(grants.map((g) => g.toJson()).toList());
    await prefs.setString(_shareGrantsKey, encoded);
  }

  Future<List<ConsentRecord>> loadConsentRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_consentRecordsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map(
          (e) => ConsentRecord.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<void> saveConsentRecords(List<ConsentRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(_consentRecordsKey, encoded);
  }

  /// Purges cached shared medication data on revocation or next sync.
  Future<void> purgeCaregiverCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_caregiverCacheKey);
  }

  /// Non-destructive schema migration v1 → v2.
  /// Captures a safety backup before writing migrated `schedules_v2` records,
  /// leaving all existing v1 medications and dose logs intact.
  Future<void> runMigrationsIfNeeded({required String defaultTimezone}) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_schemaVersionKey) ?? 1;
    if (current >= currentSchemaVersion) return;

    final existingMeds = await loadMedications();
    if (existingMeds.isNotEmpty) {
      await createSafetyBackup();
      final existingSchedules = await loadSchedules();
      final existingByMed = {for (final s in existingSchedules) s.medicationId: s};
      for (final med in existingMeds) {
        if (existingByMed.containsKey(med.id) || med.scheduleTimes.isEmpty) {
          continue;
        }
        existingSchedules.add(
          Schedule(
            id: 'sched_${med.id}',
            medicationId: med.id,
            startDate: med.startDate ?? med.createdAt,
            endDate: med.endDate,
            timezone: defaultTimezone,
            recurrence: med.recurrence,
            intervalDays: med.intervalDays,
            daysOfWeek: med.daysOfWeek,
            times: med.scheduleTimes.map((t) => t.toKey()).toList(),
            mealRelation: med.mealRelation,
            notes: med.notes.length > 280
                ? med.notes.substring(0, 280)
                : med.notes,
            isActive: med.isActive,
          ),
        );
      }
      await saveSchedules(existingSchedules);
    }

    await prefs.setInt(_schemaVersionKey, currentSchemaVersion);
  }

  /// Non-destructively inspects current persisted records without modifying them.
  Future<StorageInspection> inspectRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final meds = await loadMedications();
    final logs = await loadDoseLogs();
    final backupAtRaw = prefs.getString(_safetyBackupTimeKey);
    return StorageInspection(
      schemaVersion: prefs.getInt(_schemaVersionKey) ?? currentSchemaVersion,
      medicationCount: meds.length,
      doseLogCount: logs.length,
      hasSafetyBackup: prefs.containsKey(_safetyBackupKey),
      lastBackupAt: backupAtRaw != null ? DateTime.tryParse(backupAtRaw) : null,
    );
  }

  /// Exports a versioned JSON backup snapshot of all user data.
  Future<String> exportBackupJson() async {
    final prefs = await SharedPreferences.getInstance();
    final meds = await loadMedications();
    final logs = await loadDoseLogs();
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'themeMode': prefs.getString(_themeModeKey) ?? 'dark',
      'medications': meds.map((m) => m.toJson()).toList(),
      'doseLogs': logs.values.map((l) => l.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Stores a local safety snapshot before any restore/cleanup operation.
  Future<void> createSafetyBackup() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = await exportBackupJson();
    await prefs.setString(_safetyBackupKey, snapshot);
    await prefs.setString(
      _safetyBackupTimeKey,
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Validates and imports a backup snapshot after creating a safety backup.
  /// Defaults to `merge: true` so existing user records are never wiped silently.
  Future<void> importBackupJson(
    String rawJson, {
    bool merge = true,
  }) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup file must be a JSON object.');
    }
    final medsRaw = decoded['medications'];
    final logsRaw = decoded['doseLogs'];
    if (medsRaw is! List || logsRaw is! List) {
      throw const FormatException(
        'Backup file is missing required "medications" or "doseLogs" lists.',
      );
    }

    // Always capture a safety backup before mutating persisted records.
    await createSafetyBackup();

    final incomingMeds = medsRaw
        .map((e) => Medication.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final incomingLogs = logsRaw
        .map((e) => DoseLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    if (merge) {
      final existingMeds = await loadMedications();
      final medMap = {for (final m in existingMeds) m.id: m};
      for (final m in incomingMeds) {
        medMap[m.id] = m;
      }
      await saveMedications(medMap.values.toList());

      final existingLogs = await loadDoseLogs();
      for (final log in incomingLogs) {
        existingLogs[log.id] = log;
      }
      await saveDoseLogs(existingLogs);
    } else {
      await saveMedications(incomingMeds);
      await saveDoseLogs({for (final l in incomingLogs) l.id: l});
    }

    final themeMode = decoded['themeMode'];
    if (themeMode is String && (themeMode == 'light' || themeMode == 'dark')) {
      await saveThemeMode(themeMode);
    }
    await markInitialized();
  }

  /// Rolls back to the most recent local safety snapshot created before an import.
  /// Returns `false` if no safety backup exists.
  Future<bool> restoreSafetyBackup() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = prefs.getString(_safetyBackupKey);
    if (snapshot == null || snapshot.isEmpty) return false;
    final decoded = jsonDecode(snapshot) as Map<String, dynamic>;
    final medsRaw = decoded['medications'] as List<dynamic>? ?? const [];
    final logsRaw = decoded['doseLogs'] as List<dynamic>? ?? const [];
    final meds = medsRaw
        .map((e) => Medication.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final logs = logsRaw
        .map((e) => DoseLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    await saveMedications(meds);
    await saveDoseLogs({for (final l in logs) l.id: l});
    final themeMode = decoded['themeMode'];
    if (themeMode is String && (themeMode == 'light' || themeMode == 'dark')) {
      await saveThemeMode(themeMode);
    }
    await markInitialized();
    return true;
  }
}
