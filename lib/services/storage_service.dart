import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';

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
  static const int currentSchemaVersion = 1;

  static const String _medicationsKey = 'medications_v1';
  static const String _doseLogsKey = 'dose_logs_v1';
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
