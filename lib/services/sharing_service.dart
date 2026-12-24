import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';
import '../models/share_grant.dart';
import 'notification_service.dart';

class ShareAuthorizationException implements Exception {
  const ShareAuthorizationException(
    this.message, {
    this.statusCode = 403,
  });

  final String message;
  final int statusCode;

  @override
  String toString() => '[$statusCode] $message';
}

class InviteRateLimitException implements Exception {
  const InviteRateLimitException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Manages explicit-consent caregiver sharing, single-use 72-hour invite tokens,
/// hashed contact lookup, scope authorization, revocation, and consent records.
class SharingService {
  SharingService({this.maxInvitesPerHour = 10});

  static const Duration inviteLifetime = Duration(hours: 72);

  final int maxInvitesPerHour;
  final Uuid _uuid = const Uuid();
  final List<DateTime> _recentInvites = [];

  /// Normalizes and SHA-256 hashes a caregiver email or phone number.
  static String hashContact(String contact) {
    final normalized = contact.trim().toLowerCase();
    return sha256.convert(utf8.encode(normalized)).toString();
  }

  /// SHA-256 hashes a single-use invite token for storage & verification.
  static String hashToken(String rawToken) {
    return sha256.convert(utf8.encode(rawToken.trim())).toString();
  }

  void _checkInviteRateLimit(DateTime nowUtc) {
    final cutoff = nowUtc.subtract(const Duration(hours: 1));
    _recentInvites.removeWhere((t) => t.isBefore(cutoff));
    if (_recentInvites.length >= maxInvitesPerHour) {
      throw const InviteRateLimitException(
        'Too many invitations created in the last hour. Please wait before trying again.',
      );
    }
    _recentInvites.add(nowUtc);
  }

  /// Creates an explicit opt-in caregiver invitation with a 72-hour single-use token.
  ({ShareGrant grant, String oneTimeToken, ConsentRecord consent}) createGrant({
    required String ownerId,
    required String caregiverContact,
    required ShareScope scope,
    bool includeMedNameInAlerts = false,
    DateTime? nowUtc,
  }) {
    final cleanContact = caregiverContact.trim();
    if (cleanContact.length < 5) {
      throw const ShareAuthorizationException(
        'Enter a valid caregiver email or phone number.',
        statusCode: 400,
      );
    }
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    _checkInviteRateLimit(now);

    final oneTimeToken = _uuid.v4();
    final grantId = _uuid.v4();
    final grant = ShareGrant(
      id: grantId,
      ownerId: ownerId,
      caregiverContactHash: hashContact(cleanContact),
      scope: scope,
      status: ShareStatus.invited,
      createdAt: now,
      expiresAt: now.add(inviteLifetime),
      inviteTokenHash: hashToken(oneTimeToken),
      includeMedNameInAlerts: includeMedNameInAlerts,
    );

    final consent = ConsentRecord(
      id: _uuid.v4(),
      shareGrantId: grantId,
      action: ConsentAction.granted,
      actorId: ownerId,
      timestamp: now,
    );

    return (grant: grant, oneTimeToken: oneTimeToken, consent: consent);
  }

  /// Accepts a single-use invitation link/token within the 72-hour window.
  ShareGrant acceptInvitation({
    required ShareGrant grant,
    required String caregiverId,
    required String oneTimeToken,
    DateTime? nowUtc,
  }) {
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    if (grant.status == ShareStatus.revoked) {
      throw const ShareAuthorizationException('This invitation was revoked.');
    }
    if (grant.status != ShareStatus.invited || grant.inviteTokenHash == null) {
      throw const ShareAuthorizationException(
        'This invitation has already been used or is no longer active.',
      );
    }
    if (grant.isExpiredAt(now)) {
      throw const ShareAuthorizationException(
        'This invitation link has expired (72-hour limit).',
      );
    }
    if (grant.inviteTokenHash != hashToken(oneTimeToken)) {
      throw const ShareAuthorizationException('Invalid invitation token.');
    }

    return grant.copyWith(
      caregiverId: caregiverId,
      status: ShareStatus.active,
      acceptedAt: now,
      clearInviteToken: true,
    );
  }

  /// Immediately revokes a grant and produces an append-only [ConsentRecord].
  ({ShareGrant grant, ConsentRecord consent}) revokeGrant({
    required ShareGrant grant,
    required String actorId,
    DateTime? nowUtc,
  }) {
    if (actorId != grant.ownerId) {
      throw const ShareAuthorizationException(
        'Only the owner can revoke this share grant.',
      );
    }
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final revoked = grant.copyWith(
      status: ShareStatus.revoked,
      revokedAt: now,
      clearInviteToken: true,
    );
    final consent = ConsentRecord(
      id: _uuid.v4(),
      shareGrantId: grant.id,
      action: ConsentAction.revoked,
      actorId: actorId,
      timestamp: now,
    );
    return (grant: revoked, consent: consent);
  }

  /// Updates a grant's scope and records a [ConsentAction.scopeChanged] entry.
  ({ShareGrant grant, ConsentRecord consent}) changeScope({
    required ShareGrant grant,
    required String actorId,
    required ShareScope newScope,
    bool? includeMedNameInAlerts,
    DateTime? nowUtc,
  }) {
    if (actorId != grant.ownerId) {
      throw const ShareAuthorizationException(
        'Only the owner can modify this share grant.',
      );
    }
    if (grant.status == ShareStatus.revoked) {
      throw const ShareAuthorizationException(
        'Cannot change scope on a revoked grant.',
      );
    }
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final updated = grant.copyWith(
      scope: newScope,
      includeMedNameInAlerts: includeMedNameInAlerts,
    );
    final consent = ConsentRecord(
      id: _uuid.v4(),
      shareGrantId: grant.id,
      action: ConsentAction.scopeChanged,
      actorId: actorId,
      timestamp: now,
    );
    return (grant: updated, consent: consent);
  }

  /// Enforces authorization on every read/action:
  /// requester must be the [ownerId] OR hold an active, non-expired grant with
  /// the exact [requiredScope].
  void authorizeAccess({
    required String requesterId,
    required String ownerId,
    required ShareScope requiredScope,
    required List<ShareGrant> grants,
    DateTime? nowUtc,
  }) {
    if (requesterId == ownerId) return;
    final now = (nowUtc ?? DateTime.now().toUtc()).toUtc();

    final hasValidGrant = grants.any(
      (g) =>
          g.ownerId == ownerId &&
          g.caregiverId == requesterId &&
          g.status == ShareStatus.active &&
          !g.isExpiredAt(now) &&
          g.scope == requiredScope,
    );

    if (!hasValidGrant) {
      throw ShareAuthorizationException(
        'Access denied for scope "${requiredScope.key}".',
        statusCode: 403,
      );
    }
  }

  /// Privacy-safe missed-dose alert message for a caregiver grant.
  String buildMissedAlertForGrant({
    required ShareGrant grant,
    String? medicationName,
  }) {
    if (grant.status != ShareStatus.active ||
        grant.scope != ShareScope.receiveMissedAlerts) {
      throw const ShareAuthorizationException(
        'Grant does not permit missed-dose alerts.',
        statusCode: 403,
      );
    }
    return NotificationService.buildCaregiverMissedAlertBody(
      includeMedicationName: grant.includeMedNameInAlerts,
      medicationName: medicationName,
    );
  }
}
