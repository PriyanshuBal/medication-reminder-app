import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/share_grant.dart';
import 'sharing_service.dart';
import 'sync_coordinator.dart';

/// Production Firebase Auth + offline-first Cloud Firestore implementation of [CloudSyncAdapter].
class FirebaseSyncAdapter implements CloudSyncAdapter {
  FirebaseSyncAdapter._({required bool configured}) : _configured = configured;

  final bool _configured;
  bool _googleInitialized = false;

  /// Attempts to initialize Firebase using platform native config
  /// (`android/app/google-services.json` on Android).
  ///
  /// Gracefully returns an unconfigured instance if credentials are missing so
  /// the app continues working offline-first without crashing.
  static Future<CloudSyncAdapter> tryInitialize() async {
    try {
      await Firebase.initializeApp();
      // Enable explicit disk-backed offline persistence for Firestore.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      return FirebaseSyncAdapter._(configured: true);
    } catch (e) {
      debugPrint('Firebase not initialized (running local-only): $e');
      return const UnconfiguredCloudSyncAdapter();
    }
  }

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  @override
  bool get isConfigured => _configured;

  @override
  String? get currentUserId => _configured ? _auth.currentUser?.uid : null;

  @override
  String? get currentUserEmail => _configured ? _auth.currentUser?.email : null;

  @override
  bool get isAnonymousUser =>
      _configured ? (_auth.currentUser?.isAnonymous ?? true) : true;

  @override
  Future<String> ensureSession() async {
    final existing = _auth.currentUser;
    if (existing != null) return existing.uid;
    final cred = await _auth.signInAnonymously();
    final uid = cred.user?.uid;
    if (uid == null) {
      throw StateError('Anonymous Firebase sign-in returned no user ID.');
    }
    return uid;
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> linkEmailAccount({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    final current = _auth.currentUser;

    if (current != null && current.isAnonymous) {
      // Upgrade the anonymous user in place so their UID & cloud data stay intact.
      final credential = EmailAuthProvider.credential(
        email: trimmed,
        password: password,
      );
      await current.linkWithCredential(credential);
    } else {
      await _auth.createUserWithEmailAndPassword(
        email: trimmed,
        password: password,
      );
    }
  }

  static const String _webClientId =
      '254611852351-dipo8g30k908va0fl61v05i16bk9d6f3.apps.googleusercontent.com';

  @override
  Future<void> signInWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await googleSignIn.initialize(serverClientId: _webClientId);
        _googleInitialized = true;
      }

      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError(
          'Google Sign-In returned no ID token. Enable Google Sign-In in '
          'Firebase Console, add this APK SHA-1 fingerprint, and update '
          'android/app/google-services.json.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final current = _auth.currentUser;
      if (current != null && current.isAnonymous) {
        try {
          await current.linkWithCredential(credential);
          return;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'credential-already-in-use' &&
              e.code != 'email-already-in-use') {
            rethrow;
          }
        }
      }
      await _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw StateError(
          'Google Sign-In was canceled (or this APK SHA-1 fingerprint is not '
          'yet added in Firebase Console → Project settings).',
        );
      }
      throw StateError(
        'Google Sign-In error (${e.code.name}): ${e.description ?? "Verify Google provider and SHA-1 fingerprint in Firebase Console."}',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    await _auth.signOut();
  }

  @override
  Future<void> pushSnapshot({
    required List<Medication> medications,
    required Map<String, DoseLog> doseLogs,
    required String themeMode,
  }) async {
    final uid = await ensureSession();
    final userRef = _firestore.collection('users').doc(uid);
    final nowIso = DateTime.now().toUtc().toIso8601String();

    // Never overwrite immutable `createdAt` on existing user docs — doing so
    // causes firestore.rules `areImmutableFieldsUnchanged(['createdAt'])` to
    // reject the entire batch (user doc + all medications + all dose logs).
    final userSnap = await userRef.get();
    final userData = <String, dynamic>{
      if (currentUserEmail != null && currentUserEmail!.isNotEmpty)
        'email': currentUserEmail,
      'themeMode': themeMode,
      'schemaVersion': 2,
      if (!userSnap.exists) 'createdAt': nowIso,
      'updatedAt': nowIso,
    };

    // Fetch existing medication IDs & createdAt values so updates always
    // preserve immutable `createdAt` even across UTC/local format differences.
    final existingMedsSnap = await userRef.collection('medications').get();
    final existingCreatedAtById = <String, dynamic>{
      for (final doc in existingMedsSnap.docs)
        if (doc.data().containsKey('createdAt'))
          doc.id: doc.data()['createdAt'],
    };

    final ops = <({DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data})>[
      (ref: userRef, data: userData),
    ];

    for (final med in medications) {
      final ref = userRef.collection('medications').doc(med.id);
      final data = med.toJson()
        ..['ownerId'] = uid
        ..['createdAt'] = existingCreatedAtById.containsKey(med.id)
            ? existingCreatedAtById[med.id]
            : med.createdAt.toUtc().toIso8601String()
        ..['updatedAt'] = nowIso;
      if (med.startDate != null) {
        data['startDate'] = med.startDate!.toUtc().toIso8601String();
      }
      if (med.endDate != null) {
        data['endDate'] = med.endDate!.toUtc().toIso8601String();
      }
      ops.add((ref: ref, data: data));
    }

    for (final log in doseLogs.values) {
      final ref = userRef.collection('dose_logs').doc(log.id);
      final data = log.toJson()
        ..['scheduledDateTime'] =
            log.scheduledDateTime.toUtc().toIso8601String()
        ..['updatedAt'] = nowIso;
      if (log.actionDateTime != null) {
        data['actionDateTime'] = log.actionDateTime!.toUtc().toIso8601String();
      }
      if (log.snoozedUntil != null) {
        data['snoozedUntil'] = log.snoozedUntil!.toUtc().toIso8601String();
      }
      ops.add((ref: ref, data: data));
    }

    // Firestore enforces a max of 500 writes per batch; commit in chunks of 400.
    const chunkSize = 400;
    for (var i = 0; i < ops.length; i += chunkSize) {
      final batch = _firestore.batch();
      final end = (i + chunkSize < ops.length) ? i + chunkSize : ops.length;
      for (var j = i; j < end; j++) {
        batch.set(ops[j].ref, ops[j].data, SetOptions(merge: true));
      }
      await batch.commit();
    }
  }

  @override
  Future<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      pullSnapshot() async {
    final uid = await ensureSession();
    final userRef = _firestore.collection('users').doc(uid);

    final medsSnap = await userRef.collection('medications').get();
    final logsSnap = await userRef.collection('dose_logs').get();

    final medications = medsSnap.docs
        .map((doc) => Medication.fromJson(doc.data()))
        .toList();
    final doseLogs = <String, DoseLog>{};
    for (final doc in logsSnap.docs) {
      final log = DoseLog.fromJson(doc.data());
      doseLogs[log.id] = log;
    }

    return (medications: medications, doseLogs: doseLogs);
  }

  @override
  Stream<({List<Medication> medications, Map<String, DoseLog> doseLogs})>
      watchSnapshot() {
    final uid = currentUserId;
    if (!_configured || uid == null) {
      return const Stream.empty();
    }

    final userRef = _firestore.collection('users').doc(uid);
    List<Medication> latestMeds = const [];
    Map<String, DoseLog> latestLogs = const {};
    var medsReady = false;
    var logsReady = false;

    late StreamController<
        ({List<Medication> medications, Map<String, DoseLog> doseLogs})> ctrl;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? medsSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? logsSub;

    void emitIfReady() {
      if (!ctrl.isClosed && medsReady && logsReady) {
        ctrl.add((medications: latestMeds, doseLogs: latestLogs));
      }
    }

    ctrl = StreamController(
      onListen: () {
        medsSub = userRef.collection('medications').snapshots().listen(
          (snap) {
            latestMeds = snap.docs
                .map((doc) => Medication.fromJson(doc.data()))
                .toList();
            medsReady = true;
            emitIfReady();
          },
          onError: (Object e) {
            debugPrint('Realtime medications stream error: $e');
          },
        );
        logsSub = userRef.collection('dose_logs').snapshots().listen(
          (snap) {
            final map = <String, DoseLog>{};
            for (final doc in snap.docs) {
              final log = DoseLog.fromJson(doc.data());
              map[DoseLog.buildId(
                log.medicationId,
                log.scheduledDateTime.toLocal(),
              )] = log;
            }
            latestLogs = map;
            logsReady = true;
            emitIfReady();
          },
          onError: (Object e) {
            debugPrint('Realtime dose_logs stream error: $e');
          },
        );
      },
      onCancel: () async {
        await medsSub?.cancel();
        await logsSub?.cancel();
      },
    );

    return ctrl.stream;
  }

  @override
  Future<void> deleteRemoteMedication(String medicationId) async {
    final uid = currentUserId;
    if (!_configured || uid == null) return;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('medications')
        .doc(medicationId)
        .delete();
  }

  @override
  Future<void> upsertRemoteMedication(Medication medication) async {
    final uid = currentUserId;
    if (!_configured || uid == null) return;
    final ref = _firestore
        .collection('users')
        .doc(uid)
        .collection('medications')
        .doc(medication.id);
    final existing = await ref.get();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final data = medication.toJson()
      ..['ownerId'] = uid
      ..['createdAt'] = existing.exists &&
              existing.data()?.containsKey('createdAt') == true
          ? existing.data()!['createdAt']
          : medication.createdAt.toUtc().toIso8601String()
      ..['updatedAt'] = nowIso;
    if (medication.startDate != null) {
      data['startDate'] = medication.startDate!.toUtc().toIso8601String();
    }
    if (medication.endDate != null) {
      data['endDate'] = medication.endDate!.toUtc().toIso8601String();
    }
    await ref.set(data, SetOptions(merge: true));
  }

  @override
  Future<void> upsertRemoteDoseLog(DoseLog doseLog) async {
    final uid = currentUserId;
    if (!_configured || uid == null) return;
    final ref = _firestore
        .collection('users')
        .doc(uid)
        .collection('dose_logs')
        .doc(doseLog.id);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final data = doseLog.toJson()
      ..['scheduledDateTime'] =
          doseLog.scheduledDateTime.toUtc().toIso8601String()
      ..['updatedAt'] = nowIso;
    if (doseLog.actionDateTime != null) {
      data['actionDateTime'] =
          doseLog.actionDateTime!.toUtc().toIso8601String();
    }
    if (doseLog.snoozedUntil != null) {
      data['snoozedUntil'] = doseLog.snoozedUntil!.toUtc().toIso8601String();
    }
    await ref.set(data, SetOptions(merge: true));
  }

  @override
  Future<void> deleteRemoteDoseLog(String doseLogId) async {
    final uid = currentUserId;
    if (!_configured || uid == null) return;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('dose_logs')
        .doc(doseLogId)
        .delete();
  }

  @override
  Future<void> publishShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  }) async {
    final uid = await ensureSession();
    final batch = _firestore.batch();
    final grantRef = _firestore.collection('share_grants').doc(grant.id);
    batch.set(grantRef, grant.toJson(), SetOptions(merge: true));

    final consentRef = _firestore.collection('consent_records').doc(consent.id);
    batch.set(consentRef, consent.toJson());

    final tokenHash = grant.inviteTokenHash;
    if (tokenHash != null && tokenHash.length == 64) {
      final lookupRef = _firestore.collection('invite_lookups').doc(tokenHash);
      batch.set(lookupRef, {
        'grant_id': grant.id,
        'owner_id': uid,
        'scope': grant.scope.key,
        'expires_at': (grant.expiresAt ??
                DateTime.now().toUtc().add(SharingService.inviteLifetime))
            .toUtc()
            .toIso8601String(),
      });
    }

    await batch.commit();
  }

  @override
  Future<ShareGrant> redeemShareInvite({required String oneTimeToken}) async {
    final caregiverUid = await ensureSession();
    final tokenHash = SharingService.hashToken(oneTimeToken);
    final lookupRef = _firestore.collection('invite_lookups').doc(tokenHash);
    final lookupSnap = await lookupRef.get();
    if (!lookupSnap.exists || lookupSnap.data() == null) {
      throw const ShareAuthorizationException(
        'Invalid or already-used invite code.',
        statusCode: 404,
      );
    }

    final lookupData = lookupSnap.data()!;
    final ownerId = lookupData['owner_id'] as String? ?? '';
    if (ownerId.isEmpty) {
      throw const ShareAuthorizationException('Invite record is incomplete.');
    }
    if (ownerId == caregiverUid) {
      throw const ShareAuthorizationException(
        'You cannot redeem your own invite code on the same account.',
        statusCode: 400,
      );
    }

    final expiresAt = DateTime.tryParse(
      lookupData['expires_at'] as String? ?? '',
    )?.toUtc();
    final nowUtc = DateTime.now().toUtc();
    if (expiresAt != null && nowUtc.isAfter(expiresAt)) {
      await lookupRef.delete();
      throw const ShareAuthorizationException(
        'This invite code has expired (72-hour limit).',
      );
    }

    final scope = ShareScope.fromKey(lookupData['scope'] as String?);
    final deterministicId = '${ownerId}_$caregiverUid';
    final activeGrantRef =
        _firestore.collection('share_grants').doc(deterministicId);
    final activeGrant = ShareGrant(
      id: deterministicId,
      ownerId: ownerId,
      caregiverId: caregiverUid,
      caregiverContactHash: SharingService.hashContact(caregiverUid),
      scope: scope,
      status: ShareStatus.active,
      createdAt: nowUtc,
      acceptedAt: nowUtc,
      expiresAt: null,
      inviteTokenHash: null,
      includeMedNameInAlerts: false,
    );

    final batch = _firestore.batch();
    batch.set(activeGrantRef, activeGrant.toJson());
    batch.delete(lookupRef);
    await batch.commit();
    return activeGrant;
  }

  @override
  Future<void> revokeRemoteShareGrant({
    required ShareGrant grant,
    required ConsentRecord consent,
  }) async {
    final batch = _firestore.batch();
    final grantRef = _firestore.collection('share_grants').doc(grant.id);
    batch.set(grantRef, grant.toJson(), SetOptions(merge: true));

    final consentRef = _firestore.collection('consent_records').doc(consent.id);
    batch.set(consentRef, consent.toJson());

    // Also revoke the deterministic caregiver grant doc if a caregiver accepted.
    if (grant.caregiverId != null && grant.caregiverId!.isNotEmpty) {
      final detRef = _firestore
          .collection('share_grants')
          .doc('${grant.ownerId}_${grant.caregiverId}');
      batch.set(
        detRef,
        {
          'status': ShareStatus.revoked.key,
          'revoked_at':
              (grant.revokedAt ?? DateTime.now().toUtc()).toIso8601String(),
        },
        SetOptions(merge: true),
      );
    }

    final tokenHash = grant.inviteTokenHash;
    if (tokenHash != null && tokenHash.length == 64) {
      batch.delete(_firestore.collection('invite_lookups').doc(tokenHash));
    }

    await batch.commit();
  }

  @override
  Future<List<ShareGrant>> fetchOwnedShareGrants() async {
    final uid = currentUserId;
    if (uid == null) return const [];
    final snap = await _firestore
        .collection('share_grants')
        .where('owner_id', isEqualTo: uid)
        .get();
    return snap.docs.map((d) => ShareGrant.fromJson(d.data())).toList();
  }

  @override
  Future<List<ShareGrant>> fetchCaregiverGrants() async {
    final uid = currentUserId;
    if (uid == null) return const [];
    final snap = await _firestore
        .collection('share_grants')
        .where('caregiver_id', isEqualTo: uid)
        .where('status', isEqualTo: ShareStatus.active.key)
        .get();
    return snap.docs.map((d) => ShareGrant.fromJson(d.data())).toList();
  }

  @override
  Future<({List<Medication> medications, List<DoseLog> doseLogs})>
      fetchSharedDataForGrant(ShareGrant grant) async {
    final ownerRef = _firestore.collection('users').doc(grant.ownerId);
    final meds = <Medication>[];
    final logs = <DoseLog>[];

    if (grant.scope == ShareScope.viewSchedule ||
        (grant.scope == ShareScope.receiveMissedAlerts &&
            grant.includeMedNameInAlerts)) {
      final medsSnap = await ownerRef.collection('medications').get();
      meds.addAll(medsSnap.docs.map((d) => Medication.fromJson(d.data())));
    }

    if (grant.scope == ShareScope.viewAdherence ||
        grant.scope == ShareScope.receiveMissedAlerts) {
      final logsSnap = await ownerRef.collection('dose_logs').get();
      logs.addAll(logsSnap.docs.map((d) => DoseLog.fromJson(d.data())));
    }

    return (medications: meds, doseLogs: logs);
  }
}
