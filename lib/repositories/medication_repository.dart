import '../models/audit_event.dart';
import '../models/dose_event.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/schedule.dart';
import '../models/share_grant.dart';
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

  Future<List<Schedule>> loadSchedules();
  Future<void> saveSchedules(List<Schedule> schedules);

  Future<List<DoseEvent>> loadDoseEvents();
  Future<void> saveDoseEvents(List<DoseEvent> events);

  Future<List<AuditEvent>> loadAuditEvents();
  Future<void> saveAuditEvents(List<AuditEvent> events);

  Future<List<ShareGrant>> loadShareGrants();
  Future<void> saveShareGrants(List<ShareGrant> grants);

  Future<List<ConsentRecord>> loadConsentRecords();
  Future<void> saveConsentRecords(List<ConsentRecord> records);

  Future<void> purgeCaregiverCache();

  Future<void> runMigrationsIfNeeded({required String defaultTimezone});

  Future<StorageInspection> inspectRecords();
  Future<String> exportBackupJson();
  Future<void> createSafetyBackup();
  Future<void> importBackupJson(String rawJson, {bool merge = true});
  Future<bool> restoreSafetyBackup();
}
