import 'medication.dart';

enum DoseStatus {
  pending('Pending', 'pending'),
  taken('Taken', 'taken'),
  skipped('Skipped', 'skipped'),
  snoozed('Snoozed', 'snoozed');

  const DoseStatus(this.label, this.key);
  final String label;
  final String key;

  static DoseStatus fromKey(String? key) {
    final normalized = key?.trim().toLowerCase();
    return DoseStatus.values.firstWhere(
      (s) => s.key == normalized,
      orElse: () => DoseStatus.pending,
    );
  }
}

class DoseLog {
  const DoseLog({
    required this.id,
    required this.medicationId,
    required this.scheduledDateTime,
    required this.status,
    this.actionDateTime,
    this.snoozedUntil,
  });

  final String id;
  final String medicationId;
  final DateTime scheduledDateTime;
  final DoseStatus status;
  final DateTime? actionDateTime;
  final DateTime? snoozedUntil;

  static String buildId(String medicationId, DateTime scheduledDateTime) {
    final y = scheduledDateTime.year.toString().padLeft(4, '0');
    final m = scheduledDateTime.month.toString().padLeft(2, '0');
    final d = scheduledDateTime.day.toString().padLeft(2, '0');
    final hh = scheduledDateTime.hour.toString().padLeft(2, '0');
    final mm = scheduledDateTime.minute.toString().padLeft(2, '0');
    return '${medicationId}_$y-$m-${d}_$hh:$mm';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'medicationId': medicationId,
      'scheduledDateTime': scheduledDateTime.toIso8601String(),
      'status': status.key,
      'actionDateTime': actionDateTime?.toIso8601String(),
      'snoozedUntil': snoozedUntil?.toIso8601String(),
    };
  }

  factory DoseLog.fromJson(Map<String, dynamic> json) {
    final parsedScheduled =
        DateTime.tryParse(json['scheduledDateTime'] as String? ?? '')
                ?.toLocal() ??
            DateTime.now();
    final medId = json['medicationId'] as String? ?? '';
    final rawId = json['id'] as String? ?? '';
    return DoseLog(
      id: rawId.isNotEmpty ? rawId : buildId(medId, parsedScheduled),
      medicationId: medId,
      scheduledDateTime: parsedScheduled,
      status: DoseStatus.fromKey(json['status'] as String?),
      actionDateTime:
          DateTime.tryParse(json['actionDateTime'] as String? ?? '')?.toLocal(),
      snoozedUntil:
          DateTime.tryParse(json['snoozedUntil'] as String? ?? '')?.toLocal(),
    );
  }
}

class ScheduledDose {
  const ScheduledDose({
    required this.medication,
    required this.doseTime,
    required this.scheduledDateTime,
    this.log,
  });

  final Medication medication;
  final DoseTime doseTime;
  final DateTime scheduledDateTime;
  final DoseLog? log;

  String get id => DoseLog.buildId(medication.id, scheduledDateTime);

  DoseStatus get status => log?.status ?? DoseStatus.pending;

  bool get isOverdue {
    if (status != DoseStatus.pending && status != DoseStatus.snoozed) {
      return false;
    }
    final reference = (status == DoseStatus.snoozed && log?.snoozedUntil != null)
        ? log!.snoozedUntil!
        : scheduledDateTime;
    return DateTime.now().isAfter(reference);
  }
}
