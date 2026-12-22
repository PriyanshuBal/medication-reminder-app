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

/// Abstract contract for a cloud backend (Firebase Auth + Cloud Firestore).
abstract class CloudSyncAdapter {
  bool get isConfigured;
  String? get currentUserId;
  String? get currentUserEmail;
  bool get isAnonymousUser;

  /// Ensures a session exists (anonymous start on first launch).
  Future<String> ensureSession();

  /// Signs in an existing user with email and password.
  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates an account or upgrades an existing anonymous session.
  Future<void> linkEmailAccount({
    required String email,
    required String password,
  });

  /// Signs in or links an account using Google Sign-In.
  Future<void> signInWithGoogle();

  /// Signs out the current Firebase session.
  Future<void> signOut();

  /// Idempotent batched upload using `SetOptions(merge: true)` on `users/{uid}`.
  Future<void> pushSnapshot({
    required List<Medication> medications,
    required Map<String, DoseLog> doseLogs,
    required String themeMode,
  });

  /// Pulls the authenticated user's cloud snapshot for recovery after reinstall.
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
  String? get currentUserEmail => null;

  @override
  bool get isAnonymousUser => true;

  @override
  Future<String> ensureSession() => throw StateError(
        'Firebase is not yet connected. Add android/app/google-services.json and firebase_options.dart.',
      );

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) =>
      throw StateError(
        'Firebase Auth is not yet connected. Add google-services.json to enable sign-in.',
      );

  @override
  Future<void> linkEmailAccount({
    required String email,
    required String password,
  }) =>
      throw StateError(
        'Firebase Auth is not yet connected. Add google-services.json to create an account.',
      );

  @override
  Future<void> signInWithGoogle() => throw StateError(
        'Google Sign-In requires Firebase configuration (google-services.json).',
      );

  @override
  Future<void> signOut() async {}

  @override
  Future<void> pushSnapshot({
    required List<Medication> medications,
    required Map<String, DoseLog> doseLogs,
    required String themeMode,
  }) =>
      throw StateError(
        'Cloud Firestore is not yet connected.',
      );

  @override
  Future<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      pullSnapshot() =>
      throw StateError(
        'Cloud Firestore is not yet connected.',
      );
}
