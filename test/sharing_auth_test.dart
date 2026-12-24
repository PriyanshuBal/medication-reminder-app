import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/models/share_grant.dart';
import 'package:medication_reminder_app/services/sharing_service.dart';

void main() {
  group('Caregiver Sharing Authorization & Consent (Feature 3)', () {
    test('caregiver with view_schedule cannot access view_adherence (403)', () {
      final service = SharingService();
      final now = DateTime.utc(2026, 12, 24, 9, 0);

      final created = service.createGrant(
        ownerId: 'owner-1',
        caregiverContact: 'family@example.com',
        scope: ShareScope.viewSchedule,
        nowUtc: now,
      );

      final active = service.acceptInvitation(
        grant: created.grant,
        caregiverId: 'caregiver-1',
        oneTimeToken: created.oneTimeToken,
        nowUtc: now.add(const Duration(hours: 1)),
      );

      // Allowed for view_schedule
      expect(
        () => service.authorizeAccess(
          requesterId: 'caregiver-1',
          ownerId: 'owner-1',
          requiredScope: ShareScope.viewSchedule,
          grants: [active],
          nowUtc: now.add(const Duration(hours: 2)),
        ),
        returnsNormally,
      );

      // Denied (403) for view_adherence
      expect(
        () => service.authorizeAccess(
          requesterId: 'caregiver-1',
          ownerId: 'owner-1',
          requiredScope: ShareScope.viewAdherence,
          grants: [active],
          nowUtc: now.add(const Duration(hours: 2)),
        ),
        throwsA(
          isA<ShareAuthorizationException>()
              .having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });

    test('revocation writes ConsentRecord and blocks access (403)', () {
      final service = SharingService();
      final now = DateTime.utc(2026, 12, 24, 9, 0);

      final created = service.createGrant(
        ownerId: 'owner-1',
        caregiverContact: '+919999999999',
        scope: ShareScope.viewAdherence,
        nowUtc: now,
      );
      final active = service.acceptInvitation(
        grant: created.grant,
        caregiverId: 'caregiver-1',
        oneTimeToken: created.oneTimeToken,
        nowUtc: now.add(const Duration(minutes: 10)),
      );

      final revokedResult = service.revokeGrant(
        grant: active,
        actorId: 'owner-1',
        nowUtc: now.add(const Duration(minutes: 30)),
      );

      expect(revokedResult.grant.status, ShareStatus.revoked);
      expect(revokedResult.consent.action, ConsentAction.revoked);
      expect(revokedResult.consent.shareGrantId, active.id);
      expect(revokedResult.consent.actorId, 'owner-1');

      expect(
        () => service.authorizeAccess(
          requesterId: 'caregiver-1',
          ownerId: 'owner-1',
          requiredScope: ShareScope.viewAdherence,
          grants: [revokedResult.grant],
          nowUtc: now.add(const Duration(minutes: 31)),
        ),
        throwsA(
          isA<ShareAuthorizationException>()
              .having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });

    test('expired invitation link (>72 hours) is rejected', () {
      final service = SharingService();
      final now = DateTime.utc(2026, 12, 20, 9, 0);

      final created = service.createGrant(
        ownerId: 'owner-1',
        caregiverContact: 'caregiver@example.com',
        scope: ShareScope.viewSchedule,
        nowUtc: now,
      );

      expect(
        () => service.acceptInvitation(
          grant: created.grant,
          caregiverId: 'caregiver-2',
          oneTimeToken: created.oneTimeToken,
          nowUtc: now.add(const Duration(hours: 73)),
        ),
        throwsA(
          isA<ShareAuthorizationException>()
              .having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });

    test('missed-dose alert hides medication name unless owner opts in', () {
      final service = SharingService();
      final now = DateTime.utc(2026, 12, 24, 9, 0);

      final defaultCreated = service.createGrant(
        ownerId: 'owner-1',
        caregiverContact: 'alert@example.com',
        scope: ShareScope.receiveMissedAlerts,
        nowUtc: now,
      );
      final activeDefault = service.acceptInvitation(
        grant: defaultCreated.grant,
        caregiverId: 'caregiver-1',
        oneTimeToken: defaultCreated.oneTimeToken,
        nowUtc: now.add(const Duration(minutes: 5)),
      );
      expect(
        service.buildMissedAlertForGrant(
          grant: activeDefault,
          medicationName: 'Telma CT 40',
        ),
        'A scheduled dose was missed.',
      );

      final optIn = service.changeScope(
        grant: activeDefault,
        actorId: 'owner-1',
        newScope: ShareScope.receiveMissedAlerts,
        includeMedNameInAlerts: true,
        nowUtc: now.add(const Duration(minutes: 10)),
      );
      expect(optIn.consent.action, ConsentAction.scopeChanged);
      expect(
        service.buildMissedAlertForGrant(
          grant: optIn.grant,
          medicationName: 'Telma CT 40',
        ),
        'A scheduled dose (Telma CT 40) was missed.',
      );
    });
  });
}
