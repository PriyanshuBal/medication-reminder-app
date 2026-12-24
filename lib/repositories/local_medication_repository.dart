import '../models/audit_event.dart';
import '../models/dose_event.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/schedule.dart';
import '../models/share_grant.dart';
import '../services/storage_service.dart';
import 'medication_repository.dart';

/// Local device implementation backed by [StorageService].
class LocalMedicationRepository implements MedicationRepository {
  LocalMedicationRepository({StorageService? storageService})
      : _storage = storageService ?? StorageService();

  final StorageService _storage;

  @override
  Future<bool> hasInitialized() => _storage.hasInitialized();

  @override
  Future<void> markInitialized() => _storage.markInitialized();

  @override
  Future<String?> loadThemeMode() => _storage.loadThemeMode();

  @override
  Future<void> saveThemeMode(String mode) => _storage.saveThemeMode(mode);

  @override
  Future<bool> hasChosenGuest() => _storage.hasChosenGuest();

  @override
  Future<void> setChosenGuest(bool value) => _storage.setChosenGuest(value);

  @override
  Future<List<Medication>> loadMedications() => _storage.loadMedications();

  @override
  Future<void> saveMedications(List<Medication> medications) =>
      _storage.saveMedications(medications);

  @override
  Future<Map<String, DoseLog>> loadDoseLogs() => _storage.loadDoseLogs();

  @override
  Future<void> saveDoseLogs(Map<String, DoseLog> logs) =>
      _storage.saveDoseLogs(logs);

  @override
  Future<List<Schedule>> loadSchedules() => _storage.loadSchedules();

  @override
  Future<void> saveSchedules(List<Schedule> schedules) =>
      _storage.saveSchedules(schedules);

  @override
  Future<List<DoseEvent>> loadDoseEvents() => _storage.loadDoseEvents();

  @override
  Future<void> saveDoseEvents(List<DoseEvent> events) =>
      _storage.saveDoseEvents(events);

  @override
  Future<List<AuditEvent>> loadAuditEvents() => _storage.loadAuditEvents();

  @override
  Future<void> saveAuditEvents(List<AuditEvent> events) =>
      _storage.saveAuditEvents(events);

  @override
  Future<List<ShareGrant>> loadShareGrants() => _storage.loadShareGrants();

  @override
  Future<void> saveShareGrants(List<ShareGrant> grants) =>
      _storage.saveShareGrants(grants);

  @override
  Future<List<ConsentRecord>> loadConsentRecords() =>
      _storage.loadConsentRecords();

  @override
  Future<void> saveConsentRecords(List<ConsentRecord> records) =>
      _storage.saveConsentRecords(records);

  @override
  Future<void> purgeCaregiverCache() => _storage.purgeCaregiverCache();

  @override
  Future<void> runMigrationsIfNeeded({required String defaultTimezone}) =>
      _storage.runMigrationsIfNeeded(defaultTimezone: defaultTimezone);

  @override
  Future<StorageInspection> inspectRecords() => _storage.inspectRecords();

  @override
  Future<String> exportBackupJson() => _storage.exportBackupJson();

  @override
  Future<void> createSafetyBackup() => _storage.createSafetyBackup();

  @override
  Future<void> importBackupJson(String rawJson, {bool merge = true}) =>
      _storage.importBackupJson(rawJson, merge: merge);

  @override
  Future<bool> restoreSafetyBackup() => _storage.restoreSafetyBackup();
}
