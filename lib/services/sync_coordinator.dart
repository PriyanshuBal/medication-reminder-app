import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/share_grant.dart';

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

  /// Watches realtime updates for the signed-in user's medications & dose logs.
  Stream<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      watchSnapshot();

  /// Deletes a single medication document from the user's cloud collection.
  Future<void> deleteRemoteMedication(String medicationId);

  /// Fast single-doc upsert for a medication (avoids full snapshot reads).
  Future<void> upsertRemoteMedication(Medication medication);

  /// Fast single-doc upsert for a dose log (makes Taken/Skip/Snooze instant).
  Future<void> upsertRemoteDoseLog(DoseLog doseLog);

  /// Fast single-doc delete for a dose log (propagates UNDO across devices).
  Future<void> deleteRemoteDoseLog(String doseLogId);

  /// Publishes a newly created caregiver invite & single-use lookup hash.
  Future<void> publishShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  });

  /// Redeems a single-use invite token on the caregiver's device.
  Future<ShareGrant> redeemShareInvite({required String oneTimeToken});

  /// Revokes a share grant remotely and appends a `revoked` consent record.
  Future<void> revokeRemoteShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  });

  /// Lists grants where the signed-in user is the owner.
  Future<List<ShareGrant>> fetchOwnedShareGrants();

  /// Lists active grants where the signed-in user is the caregiver.
  Future<List<ShareGrant>> fetchCaregiverGrants();

  /// Fetches read-only shared data strictly permitted by [grant.scope].
  Future<({List<Medication> medications, List<DoseLog> doseLogs})>
      fetchSharedDataForGrant(ShareGrant grant);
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

  @override
  Stream<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      watchSnapshot() => const Stream.empty();

  @override
  Future<void> deleteRemoteMedication(String medicationId) async {}

  @override
  Future<void> upsertRemoteMedication(Medication medication) async {}

  @override
  Future<void> upsertRemoteDoseLog(DoseLog doseLog) async {}

  @override
  Future<void> deleteRemoteDoseLog(String doseLogId) async {}

  @override
  Future<void> publishShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  }) async {}

  @override
  Future<ShareGrant> redeemShareInvite({required String oneTimeToken}) =>
      throw StateError(
        'Cloud Firestore is not yet connected. Sign in with Firebase to redeem invites across devices.',
      );

  @override
  Future<void> revokeRemoteShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  }) async {}

  @override
  Future<List<ShareGrant>> fetchOwnedShareGrants() async => const [];

  @override
  Future<List<ShareGrant>> fetchCaregiverGrants() async => const [];

  @override
  Future<({List<Medication> medications, List<DoseLog> doseLogs})>
      fetchSharedDataForGrant(ShareGrant grant) async =>
          (medications: const <Medication>[], doseLogs: const <DoseLog>[]);
}
