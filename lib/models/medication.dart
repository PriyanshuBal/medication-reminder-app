import 'package:flutter/material.dart';
import 'schedule.dart';

enum MedicationForm {
  tablet('Tablet', 'tablet'),
  capsule('Capsule', 'capsule'),
  liquid('Liquid', 'liquid'),
  injection('Injection', 'injection'),
  drops('Drops', 'drops'),
  inhaler('Inhaler', 'inhaler');

  const MedicationForm(this.label, this.key);
  final String label;
  final String key;

  static MedicationForm fromKey(String? key) {
    return MedicationForm.values.firstWhere(
      (f) => f.key == key,
      orElse: () => MedicationForm.tablet,
    );
  }
}

class DoseTime {
  const DoseTime({required this.hour, required this.minute});

  final int hour;
  final int minute;

  TimeOfDay toTimeOfDay() => TimeOfDay(hour: hour, minute: minute);

  int get totalMinutes => hour * 60 + minute;

  String get dayPeriodLabel {
    if (hour < 12) return 'Morning';
    if (hour < 17) return 'Afternoon';
    if (hour < 21) return 'Evening';
    return 'Night';
  }

  String toFormattedString({bool use24Hour = false}) {
    if (use24Hour) {
      return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    }
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h:${minute.toString().padLeft(2, '0')} $period';
  }

  String toKey() => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {'hour': hour, 'minute': minute};

  factory DoseTime.fromJson(Map<String, dynamic> json) {
    return DoseTime(
      hour: json['hour'] as int? ?? 8,
      minute: json['minute'] as int? ?? 0,
    );
  }

  factory DoseTime.fromTimeOfDay(TimeOfDay time) {
    return DoseTime(hour: time.hour, minute: time.minute);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DoseTime && hour == other.hour && minute == other.minute;

  @override
  int get hashCode => Object.hash(hour, minute);
}

class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.unit,
    required this.form,
    required this.instructions,
    required this.colorValue,
    required this.stockCount,
    required this.lowStockThreshold,
    required this.scheduleTimes,
    required this.daysOfWeek,
    required this.isActive,
    required this.notes,
    required this.createdAt,
    this.composition = '',
    this.ownerId,
    this.mealRelation = MealRelation.none,
    this.recurrence = RecurrenceType.daily,
    this.intervalDays = 2,
    this.startDate,
    this.endDate,
  });

  final String id;
  final String name;
  final String dosage;
  final String unit;
  final MedicationForm form;
  final String instructions;
  final int colorValue;
  final int stockCount;
  final int lowStockThreshold;
  final List<DoseTime> scheduleTimes;

  /// Empty list means every day. Otherwise uses DateTime weekday integers (1=Mon..7=Sun).
  final List<int> daysOfWeek;
  final bool isActive;
  final String notes;
  final DateTime createdAt;

  /// Feature 1 extended fields (backwards-compatible defaults for v1 records).
  final String composition;
  final String? ownerId;
  final MealRelation mealRelation;
  final RecurrenceType recurrence;
  final int intervalDays;
  final DateTime? startDate;
  final DateTime? endDate;

  String get brandName => name;
  String get strength => dosageLabel;

  Color get color => Color(colorValue);

  String get dosageLabel => '$dosage $unit'.trim();

  bool get isLowStock => stockCount <= lowStockThreshold;

  String get scheduleSummary {
    if (recurrence == RecurrenceType.everyNDays) {
      return 'Every $intervalDays days';
    }
    if (daysOfWeek.isEmpty || daysOfWeek.length == 7) {
      return 'Every day';
    }
    const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
    final sorted = [...daysOfWeek]..sort();
    if (sorted.length == 5 &&
        sorted.first == 1 &&
        sorted.last == 5) {
      return 'Weekdays';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return 'Weekends';
    }
    return sorted.map((d) => names[d] ?? '').join(', ');
  }

  bool isScheduledOn(DateTime date) {
    if (!isActive) return false;
    final dateOnly = DateTime(date.year, date.month, date.day);
    final effectiveStart = startDate ?? createdAt;
    final startOnly = DateTime(
      effectiveStart.year,
      effectiveStart.month,
      effectiveStart.day,
    );
    if (dateOnly.isBefore(startOnly)) return false;
    if (endDate != null) {
      final endOnly = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (dateOnly.isAfter(endOnly)) return false;
    }
    if (recurrence == RecurrenceType.everyNDays) {
      final safeInterval = intervalDays < 2 ? 2 : intervalDays;
      return dateOnly.difference(startOnly).inDays % safeInterval == 0;
    }
    if (daysOfWeek.isEmpty) return true;
    return daysOfWeek.contains(date.weekday);
  }

  Medication copyWith({
    String? id,
    String? name,
    String? dosage,
    String? unit,
    MedicationForm? form,
    String? instructions,
    int? colorValue,
    int? stockCount,
    int? lowStockThreshold,
    List<DoseTime>? scheduleTimes,
    List<int>? daysOfWeek,
    bool? isActive,
    String? notes,
    DateTime? createdAt,
    String? composition,
    String? ownerId,
    MealRelation? mealRelation,
    RecurrenceType? recurrence,
    int? intervalDays,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
  }) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      unit: unit ?? this.unit,
      form: form ?? this.form,
      instructions: instructions ?? this.instructions,
      colorValue: colorValue ?? this.colorValue,
      stockCount: stockCount ?? this.stockCount,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      scheduleTimes: scheduleTimes ?? this.scheduleTimes,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      isActive: isActive ?? this.isActive,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      composition: composition ?? this.composition,
      ownerId: ownerId ?? this.ownerId,
      mealRelation: mealRelation ?? this.mealRelation,
      recurrence: recurrence ?? this.recurrence,
      intervalDays: intervalDays ?? this.intervalDays,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      'unit': unit,
      'form': form.key,
      'instructions': instructions,
      'colorValue': colorValue,
      'stockCount': stockCount,
      'lowStockThreshold': lowStockThreshold,
      'scheduleTimes': scheduleTimes.map((t) => t.toJson()).toList(),
      'daysOfWeek': daysOfWeek,
      'isActive': isActive,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'composition': composition,
      'ownerId': ownerId,
      'mealRelation': mealRelation.key,
      'recurrence': recurrence.key,
      'intervalDays': intervalDays,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
    };
  }

  factory Medication.fromJson(Map<String, dynamic> json) {
    final timesRaw = json['scheduleTimes'] as List<dynamic>? ?? const [];
    final daysRaw = json['daysOfWeek'] as List<dynamic>? ?? const [];
    final days = daysRaw.map((e) => e as int).toList();
    final recurrenceRaw = json['recurrence'] as String?;
    return Medication(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unnamed',
      dosage: json['dosage'] as String? ?? '',
      unit: json['unit'] as String? ?? 'mg',
      form: MedicationForm.fromKey(json['form'] as String?),
      instructions: json['instructions'] as String? ?? '',
      colorValue: json['colorValue'] as int? ?? 0xFF0D7C66,
      stockCount: json['stockCount'] as int? ?? 30,
      lowStockThreshold: json['lowStockThreshold'] as int? ?? 7,
      scheduleTimes: timesRaw
          .map((e) => DoseTime.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes)),
      daysOfWeek: days,
      isActive: json['isActive'] as bool? ?? true,
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      composition: json['composition'] as String? ?? '',
      ownerId: json['ownerId'] as String?,
      mealRelation: MealRelation.fromKey(json['mealRelation'] as String?),
      recurrence: recurrenceRaw != null
          ? RecurrenceType.fromKey(recurrenceRaw)
          : (days.isNotEmpty && days.length < 7
              ? RecurrenceType.weekly
              : RecurrenceType.daily),
      intervalDays: json['intervalDays'] as int? ?? 2,
      startDate: json['startDate'] != null
          ? DateTime.tryParse(json['startDate'] as String)
          : null,
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'] as String)
          : null,
    );
  }
}
