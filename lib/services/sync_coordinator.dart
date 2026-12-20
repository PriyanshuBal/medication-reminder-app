import '../models/dose_log.dart';
import '../models/medication.dart';

enum SyncState {
  localOnly('LOCAL ONLY'),
  syncing('SYNCING'),
  synced('SYNCED'),
  error('SYNC ERROR');

  const SyncState(this.label);
  final String label;
}

/// Abstract contract for a cloud backend (e.g., Firebase Auth + Cloud Firestore).
/// Once `firebase_options.dart` and `google-services.json` are configured,
/// implement this adapter with anonymous sign-in + optional email/password linking
/// and `FirebaseFirestore.instance` offline persistence.
abstract class CloudSyncAdapter {
  bool get isConfigured;
  String? get currentUserId;
  bool get isAnonymousUser;

  /// Ensures a session exists (anonymous start on first launch).
  Future<String> ensureSession();

  /// Links an anonymous session to an email/password account so data survives reinstalls.
  Future<void> linkEmailAccount({
    required String email,
    required String password,
  });

  /// Idempotent batched upload using `SetOptions(merge: true)` on `users/{uid}`.
  Future<void> pushSnapshot({
    required List<Medication> medications,
    required Map<String, DoseLog> doseLogs,
    required String themeMode,
  });

  /// Pulls the authenticated user's cloud snapshot for recovery on a new device.
  Future<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      pullSnapshot();
}

/// Default offline-first adapter used until Firebase credentials are connected.
class UnconfiguredCloudSyncAdapter implements CloudSyncAdapter {
  const UnconfiguredCloudSyncAdapter();

  @override
  bool get isConfigured => false;

  @override
  String? get currentUserId => null;

  @override
  bool get isAnonymousUser => true;

  @override
  Future<String> ensureSession() => throw StateError(
        'Firebase is not yet configured. Add google-services.json and firebase_options.dart.',
      );

  @override
  Future<void> linkEmailAccount({
    required String email,
    required String password,
  }) =>
      throw StateError(
        'Firebase Auth is not yet configured.',
      );

  @override
  Future<void> pushSnapshot({
    required List<Medication> medications,
    required Map<String, DoseLog> doseLogs,
    required String themeMode,
  }) =>
      throw StateError(
        'Cloud Firestore is not yet configured.',
      );

  @override
  Future<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      pullSnapshot() =>
      throw StateError(
        'Cloud Firestore is not yet configured.',
      );
}
