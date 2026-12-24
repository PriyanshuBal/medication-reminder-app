enum RecurrenceType {
  daily('Daily', 'daily'),
  everyNDays('Every N days', 'every_n_days'),
  weekly('Weekly', 'weekly');

  const RecurrenceType(this.label, this.key);
  final String label;
  final String key;

  static RecurrenceType fromKey(String? key) {
    return RecurrenceType.values.firstWhere(
      (r) => r.key == key,
      orElse: () => RecurrenceType.daily,
    );
  }
}

enum MealRelation {
  none('No meal relation', 'none', ''),
  beforeFood('Before food', 'before_food', 'before food'),
  withFood('With food', 'with_food', 'with food'),
  afterFood('After food', 'after_food', 'after food');

  const MealRelation(this.label, this.key, this.notificationPhrase);
  final String label;
  final String key;
  final String notificationPhrase;

  static MealRelation fromKey(String? key) {
    return MealRelation.values.firstWhere(
      (m) => m.key == key,
      orElse: () => MealRelation.none,
    );
  }

  /// Formats privacy-safe reminder copy including the meal flag when present.
  String formatReminderBody(String medicationName, {String dosageLabel = ''}) {
    final suffix =
        notificationPhrase.isNotEmpty ? ' $notificationPhrase' : '';
    final dosagePart = dosageLabel.isNotEmpty ? ' ($dosageLabel)' : '';
    return 'Take $medicationName$dosagePart$suffix.';
  }
}

class ScheduleValidationException implements Exception {
  const ScheduleValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Schedule {
  const Schedule({
    required this.id,
    required this.medicationId,
    required this.startDate,
    required this.timezone,
    required this.recurrence,
    required this.times,
    required this.mealRelation,
    required this.isActive,
    this.endDate,
    this.intervalDays = 2,
    this.daysOfWeek = const [],
    this.notes,
  });

  final String id;
  final String medicationId;

  /// Calendar date when the schedule begins (local date-only semantics).
  final DateTime startDate;

  /// Optional inclusive end date (must be after [startDate] when set).
  final DateTime? endDate;

  /// IANA timezone identifier, e.g. `"Asia/Kolkata"` or `"America/New_York"`.
  final String timezone;

  final RecurrenceType recurrence;

  /// Used when [recurrence] is [RecurrenceType.everyNDays].
  final int intervalDays;

  /// Used when [recurrence] is [RecurrenceType.weekly] (1=Mon..7=Sun).
  final List<int> daysOfWeek;

  /// Local wall-clock times stored strictly in `HH:mm` format (24-hour).
  final List<String> times;

  final MealRelation mealRelation;

  /// Optional schedule notes (max 280 characters).
  final String? notes;

  final bool isActive;

  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  /// Validates schedule rules and throws [ScheduleValidationException] on violation.
  void validate() {
    if (times.isEmpty) {
      throw const ScheduleValidationException(
        'Schedule must include at least one reminder time.',
      );
    }

    final seen = <String>{};
    for (final t in times) {
      if (!_timePattern.hasMatch(t)) {
        throw ScheduleValidationException(
          'Invalid time format "$t". Expected HH:mm (24-hour).',
        );
      }
      if (!seen.add(t)) {
        throw ScheduleValidationException(
          'Duplicate reminder time "$t" is not allowed.',
        );
      }
    }

    if (endDate != null) {
      final startOnly = DateTime(startDate.year, startDate.month, startDate.day);
      final endOnly = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (!endOnly.isAfter(startOnly)) {
        throw const ScheduleValidationException(
          'End date must be after start date.',
        );
      }
    }

    if (recurrence == RecurrenceType.everyNDays && intervalDays < 2) {
      throw const ScheduleValidationException(
        'Every-N-days interval must be at least 2 days.',
      );
    }

    if (recurrence == RecurrenceType.weekly && daysOfWeek.isEmpty) {
      throw const ScheduleValidationException(
        'Weekly schedule must specify at least one day of the week.',
      );
    }

    if (notes != null && notes!.length > 280) {
      throw const ScheduleValidationException(
        'Schedule notes cannot exceed 280 characters.',
      );
    }
  }

  String get recurrenceSummary {
    return switch (recurrence) {
      RecurrenceType.daily => 'Daily',
      RecurrenceType.everyNDays => 'Every $intervalDays days',
      RecurrenceType.weekly => _weeklySummary(),
    };
  }

  String _weeklySummary() {
    if (daysOfWeek.isEmpty || daysOfWeek.length == 7) return 'Daily';
    const names = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    final sorted = [...daysOfWeek]..sort();
    if (sorted.length == 5 && sorted.first == 1 && sorted.last == 5) {
      return 'Weekdays';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return 'Weekends';
    }
    return sorted.map((d) => names[d] ?? '').join(', ');
  }

  Schedule copyWith({
    String? id,
    String? medicationId,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? timezone,
    RecurrenceType? recurrence,
    int? intervalDays,
    List<int>? daysOfWeek,
    List<String>? times,
    MealRelation? mealRelation,
    String? notes,
    bool isActive = true,
  }) {
    return Schedule(
      id: id ?? this.id,
      medicationId: medicationId ?? this.medicationId,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      timezone: timezone ?? this.timezone,
      recurrence: recurrence ?? this.recurrence,
      intervalDays: intervalDays ?? this.intervalDays,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      times: times ?? this.times,
      mealRelation: mealRelation ?? this.mealRelation,
      notes: notes ?? this.notes,
      isActive: isActive,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'medication_id': medicationId,
      'start_date':
          '${startDate.year.toString().padLeft(4, '0')}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}',
      'end_date': endDate == null
          ? null
          : '${endDate!.year.toString().padLeft(4, '0')}-${endDate!.month.toString().padLeft(2, '0')}-${endDate!.day.toString().padLeft(2, '0')}',
      'timezone': timezone,
      'recurrence': recurrence.key,
      'interval_days': intervalDays,
      'days_of_week': daysOfWeek,
      'times': times,
      'meal_relation': mealRelation.key,
      'notes': notes,
      'is_active': isActive,
    };
  }

  factory Schedule.fromJson(Map<String, dynamic> json) {
    final daysRaw = json['days_of_week'] as List<dynamic>? ?? const [];
    final timesRaw = json['times'] as List<dynamic>? ?? const [];
    return Schedule(
      id: json['id'] as String? ?? '',
      medicationId: json['medication_id'] as String? ?? '',
      startDate: DateTime.tryParse(json['start_date'] as String? ?? '') ??
          DateTime.now(),
      endDate: json['end_date'] != null
          ? DateTime.tryParse(json['end_date'] as String)
          : null,
      timezone: json['timezone'] as String? ?? 'Asia/Kolkata',
      recurrence: RecurrenceType.fromKey(json['recurrence'] as String?),
      intervalDays: json['interval_days'] as int? ?? 2,
      daysOfWeek: daysRaw.map((e) => e as int).toList(),
      times: timesRaw.map((e) => e as String).toList(),
      mealRelation: MealRelation.fromKey(json['meal_relation'] as String?),
      notes: json['notes'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
