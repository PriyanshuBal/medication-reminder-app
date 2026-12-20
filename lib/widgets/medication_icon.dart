import 'package:flutter/material.dart';
import '../models/medication.dart';

class MedicationIcon extends StatelessWidget {
  const MedicationIcon({
    super.key,
    required this.form,
    required this.color,
    this.size = 44,
  });

  final MedicationForm form;
  final Color color;
  final double size;

  static IconData iconForForm(MedicationForm form) {
    return switch (form) {
      MedicationForm.tablet => Icons.medication_rounded,
      MedicationForm.capsule => Icons.medication_outlined,
      MedicationForm.liquid => Icons.water_drop_rounded,
      MedicationForm.injection => Icons.vaccines_rounded,
      MedicationForm.drops => Icons.opacity_rounded,
      MedicationForm.inhaler => Icons.air_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.38 : 0.28),
          width: 1,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.18),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: Icon(
        iconForForm(form),
        color: color,
        size: size * 0.52,
      ),
    );
  }
}
