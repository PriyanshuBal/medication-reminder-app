import '../models/dose_log.dart';
import '../models/medication.dart';
import '../services/storage_service.dart';

/// Persistence contract separating state/business logic from storage backends
/// (local `SharedPreferences` today, offline-first Cloud Firestore when connected).
abstract class MedicationRepository {
  Future<bool> hasInitialized();
  Future<void> markInitialized();

  Future<String?> loadThemeMode();
  Future<void> saveThemeMode(String mode);

  Future<bool> hasChosenGuest();
  Future<void> setChosenGuest(bool value);

  Future<List<Medication>> loadMedications();
  Future<void> saveMedications(List<Medication> medications);

  Future<Map<String, DoseLog>> loadDoseLogs();
  Future<void> saveDoseLogs(Map<String, DoseLog> logs);

  Future<StorageInspection> inspectRecords();
  Future<String> exportBackupJson();
  Future<void> createSafetyBackup();
  Future<void> importBackupJson(String rawJson, {bool merge = true});
  Future<bool> restoreSafetyBackup();
}
