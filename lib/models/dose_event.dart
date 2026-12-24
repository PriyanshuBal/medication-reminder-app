enum DoseEventStatus {
  pending('Pending', 'pending'),
  taken('Taken', 'taken'),
  skipped('Skipped', 'skipped'),
  missed('Missed', 'missed');

  const DoseEventStatus(this.label, this.key);
  final String label;
  final String key;

  static DoseEventStatus fromKey(String? key) {
    return DoseEventStatus.values.firstWhere(
      (s) => s.key == key,
      orElse: () => DoseEventStatus.pending,
    );
  }
}

class DoseEvent {
  const DoseEvent({
    required this.id,
    required this.scheduleId,
    required this.scheduledAt,
    required this.status,
    this.actionedAt,
  });

  final String id;
  final String scheduleId;

  /// Canonical UTC instant computed from the schedule's local wall-clock time
  /// and IANA timezone.
  final DateTime scheduledAt;

  final DoseEventStatus status;

  /// Nullable UTC timestamp recording when the user actioned this dose.
  final DateTime? actionedAt;

  /// Builds a deterministic ID so regenerating a rolling window never creates
  /// duplicate events for the same schedule + UTC instant.
  static String buildId(String scheduleId, DateTime scheduledAtUtc) {
    final utc = scheduledAtUtc.toUtc();
    return '${scheduleId}_${utc.toIso8601String()}';
  }

  DoseEvent copyWith({
    String? id,
    String? scheduleId,
    DateTime? scheduledAt,
    DoseEventStatus? status,
    DateTime? actionedAt,
  }) {
    return DoseEvent(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      actionedAt: actionedAt ?? this.actionedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'schedule_id': scheduleId,
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'status': status.key,
      'actioned_at': actionedAt?.toUtc().toIso8601String(),
    };
  }

  factory DoseEvent.fromJson(Map<String, dynamic> json) {
    return DoseEvent(
      id: json['id'] as String? ?? '',
      scheduleId: json['schedule_id'] as String? ?? '',
      scheduledAt:
          (DateTime.tryParse(json['scheduled_at'] as String? ?? '') ??
                  DateTime.now())
              .toUtc(),
      status: DoseEventStatus.fromKey(json['status'] as String?),
      actionedAt: json['actioned_at'] != null
          ? DateTime.tryParse(json['actioned_at'] as String)?.toUtc()
          : null,
    );
  }
}
