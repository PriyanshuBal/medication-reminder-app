enum ShareScope {
  viewSchedule('View schedule', 'view_schedule'),
  viewAdherence('View adherence', 'view_adherence'),
  receiveMissedAlerts('Receive missed-dose alerts', 'receive_missed_alerts');

  const ShareScope(this.label, this.key);
  final String label;
  final String key;

  static ShareScope fromKey(String? key) {
    return ShareScope.values.firstWhere(
      (s) => s.key == key,
      orElse: () => ShareScope.viewSchedule,
    );
  }
}

enum ShareStatus {
  invited('Invited', 'invited'),
  active('Active', 'active'),
  revoked('Revoked', 'revoked'),
  expired('Expired', 'expired');

  const ShareStatus(this.label, this.key);
  final String label;
  final String key;

  static ShareStatus fromKey(String? key) {
    return ShareStatus.values.firstWhere(
      (s) => s.key == key,
      orElse: () => ShareStatus.invited,
    );
  }
}

enum ConsentAction {
  granted('Granted', 'granted'),
  revoked('Revoked', 'revoked'),
  scopeChanged('Scope changed', 'scope_changed');

  const ConsentAction(this.label, this.key);
  final String label;
  final String key;

  static ConsentAction fromKey(String? key) {
    return ConsentAction.values.firstWhere(
      (a) => a.key == key,
      orElse: () => ConsentAction.granted,
    );
  }
}

class ShareGrant {
  const ShareGrant({
    required this.id,
    required this.ownerId,
    required this.caregiverContactHash,
    required this.scope,
    required this.status,
    required this.createdAt,
    this.caregiverId,
    this.acceptedAt,
    this.revokedAt,
    this.expiresAt,
    this.inviteTokenHash,
    this.includeMedNameInAlerts = false,
  });

  final String id;
  final String ownerId;
  final String? caregiverId;

  /// SHA-256 hash of normalized caregiver email or phone number (never stored in plaintext).
  final String caregiverContactHash;

  final ShareScope scope;
  final ShareStatus status;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? revokedAt;
  final DateTime? expiresAt;

  /// SHA-256 hash of the single-use invite token (cleared upon accept or revoke).
  final String? inviteTokenHash;

  /// Privacy default: `false` so missed-dose alerts send no medication name
  /// unless the owner explicitly enables this separately.
  final bool includeMedNameInAlerts;

  bool isExpiredAt(DateTime nowUtc) {
    if (status == ShareStatus.expired) return true;
    if (expiresAt != null && nowUtc.toUtc().isAfter(expiresAt!.toUtc())) {
      return true;
    }
    return false;
  }

  ShareGrant copyWith({
    String? caregiverId,
    ShareScope? scope,
    ShareStatus? status,
    DateTime? acceptedAt,
    DateTime? revokedAt,
    DateTime? expiresAt,
    String? inviteTokenHash,
    bool clearInviteToken = false,
    bool? includeMedNameInAlerts,
  }) {
    return ShareGrant(
      id: id,
      ownerId: ownerId,
      caregiverId: caregiverId ?? this.caregiverId,
      caregiverContactHash: caregiverContactHash,
      scope: scope ?? this.scope,
      status: status ?? this.status,
      createdAt: createdAt,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      revokedAt: revokedAt ?? this.revokedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      inviteTokenHash:
          clearInviteToken ? null : (inviteTokenHash ?? this.inviteTokenHash),
      includeMedNameInAlerts:
          includeMedNameInAlerts ?? this.includeMedNameInAlerts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      'caregiver_id': caregiverId,
      'caregiver_contact_hash': caregiverContactHash,
      'scope': scope.key,
      'status': status.key,
      'created_at': createdAt.toUtc().toIso8601String(),
      'accepted_at': acceptedAt?.toUtc().toIso8601String(),
      'revoked_at': revokedAt?.toUtc().toIso8601String(),
      'expires_at': expiresAt?.toUtc().toIso8601String(),
      'invite_token_hash': inviteTokenHash,
      'include_med_name_in_alerts': includeMedNameInAlerts,
    };
  }

  factory ShareGrant.fromJson(Map<String, dynamic> json) {
    return ShareGrant(
      id: json['id'] as String? ?? '',
      ownerId: json['owner_id'] as String? ?? '',
      caregiverId: json['caregiver_id'] as String?,
      caregiverContactHash: json['caregiver_contact_hash'] as String? ?? '',
      scope: ShareScope.fromKey(json['scope'] as String?),
      status: ShareStatus.fromKey(json['status'] as String?),
      createdAt: (DateTime.tryParse(json['created_at'] as String? ?? '') ??
              DateTime.now())
          .toUtc(),
      acceptedAt: json['accepted_at'] != null
          ? DateTime.tryParse(json['accepted_at'] as String)?.toUtc()
          : null,
      revokedAt: json['revoked_at'] != null
          ? DateTime.tryParse(json['revoked_at'] as String)?.toUtc()
          : null,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'] as String)?.toUtc()
          : null,
      inviteTokenHash: json['invite_token_hash'] as String?,
      includeMedNameInAlerts:
          json['include_med_name_in_alerts'] as bool? ?? false,
    );
  }
}

class ConsentRecord {
  const ConsentRecord({
    required this.id,
    required this.shareGrantId,
    required this.action,
    required this.actorId,
    required this.timestamp,
  });

  final String id;
  final String shareGrantId;
  final ConsentAction action;
  final String actorId;
  final DateTime timestamp;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'share_grant_id': shareGrantId,
      'action': action.key,
      'actor_id': actorId,
      'timestamp': timestamp.toUtc().toIso8601String(),
    };
  }

  factory ConsentRecord.fromJson(Map<String, dynamic> json) {
    return ConsentRecord(
      id: json['id'] as String? ?? '',
      shareGrantId: json['share_grant_id'] as String? ?? '',
      action: ConsentAction.fromKey(json['action'] as String?),
      actorId: json['actor_id'] as String? ?? '',
      timestamp: (DateTime.tryParse(json['timestamp'] as String? ?? '') ??
              DateTime.now())
          .toUtc(),
    );
  }
}
