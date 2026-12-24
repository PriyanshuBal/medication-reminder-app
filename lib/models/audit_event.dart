/// Privacy-safe audit log entry recording sensitive actions without storing
/// medication names, doses, patient names, or other health content.
class AuditEvent {
  const AuditEvent({
    required this.id,
    required this.action,
    required this.timestampUtc,
    this.rangeKey,
  });

  final String id;
  final String action;
  final DateTime timestampUtc;
  final String? rangeKey;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'action': action,
      'timestamp_utc': timestampUtc.toUtc().toIso8601String(),
      'range_key': rangeKey,
    };
  }

  factory AuditEvent.fromJson(Map<String, dynamic> json) {
    return AuditEvent(
      id: json['id'] as String? ?? '',
      action: json['action'] as String? ?? 'unknown',
      timestampUtc:
          (DateTime.tryParse(json['timestamp_utc'] as String? ?? '') ??
                  DateTime.now())
              .toUtc(),
      rangeKey: json['range_key'] as String?,
    );
  }
}
