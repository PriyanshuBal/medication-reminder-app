import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';

class StorageService {
  static const String _medicationsKey = 'medications_v1';
  static const String _doseLogsKey = 'dose_logs_v1';
  static const String _initializedKey = 'has_initialized_v1';
  static const String _themeModeKey = 'theme_mode_v1';

  Future<String?> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeModeKey);
  }

  Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode);
  }

  Future<bool> hasInitialized() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_initializedKey) ?? false;
  }

  Future<void> markInitialized() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_initializedKey, true);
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
}
