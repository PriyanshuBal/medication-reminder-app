import 'package:flutter/material.dart';
import '../models/dose_log.dart';
import '../theme/app_theme.dart';
import 'medication_icon.dart';

class DoseCard extends StatelessWidget {
  const DoseCard({
    super.key,
    required this.dose,
    required this.onTake,
    required this.onSkip,
    required this.onSnooze,
    required this.onUndo,
    this.showActions = true,
  });

  final ScheduledDose dose;
  final VoidCallback onTake;
  final VoidCallback onSkip;
  final VoidCallback onSnooze;
  final VoidCallback onUndo;
  final bool showActions;

  Color _statusColor(DoseStatus status) {
    return switch (status) {
      DoseStatus.taken => AppTheme.statusTaken,
      DoseStatus.skipped => AppTheme.statusSkipped,
      DoseStatus.snoozed => AppTheme.statusSnoozed,
      DoseStatus.pending => AppTheme.statusPending,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final med = dose.medication;
    final status = dose.status;
    final isResolved = status == DoseStatus.taken || status == DoseStatus.skipped;
    final statusColor = _statusColor(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MedicationIcon(form: med.form, color: med.color, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              med.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                decoration: status == DoseStatus.skipped
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          _StatusBadge(
                            status: status,
                            color: statusColor,
                            isOverdue: dose.isOverdue,
                            snoozedUntil: dose.log?.snoozedUntil,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${med.dosageLabel} • ${med.form.label}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (med.instructions.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          med.instructions,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: dose.isOverdue
                                ? AppTheme.statusSkipped
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            dose.doseTime.toFormattedString(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: dose.isOverdue
                                  ? AppTheme.statusSkipped
                                  : theme.colorScheme.primary,
                            ),
                          ),
                          if (med.isLowStock) ...[
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 14,
                              color: AppTheme.lowStockAmber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${med.stockCount} left',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppTheme.lowStockAmber,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (showActions) ...[
              const SizedBox(height: 12),
              if (isResolved)
                Row(
                  children: [
                    Icon(
                      status == DoseStatus.taken
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      size: 16,
                      color: statusColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      status == DoseStatus.taken
                          ? 'Logged as taken'
                          : 'Marked as skipped',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: onUndo,
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: const Text('Undo'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: onTake,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Take'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onSnooze,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Snooze'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'Skip dose',
                      onPressed: onSkip,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      style: IconButton.styleFrom(
                        foregroundColor: AppTheme.statusSkipped,
                        side: BorderSide(
                          color: AppTheme.statusSkipped.withValues(alpha: 0.35),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.status,
    required this.color,
    required this.isOverdue,
    this.snoozedUntil,
  });

  final DoseStatus status;
  final Color color;
  final bool isOverdue;
  final DateTime? snoozedUntil;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color effectiveColor;

    if (status == DoseStatus.snoozed) {
      effectiveColor = AppTheme.statusSnoozed;
      label = snoozedUntil != null
          ? 'Snoozed'
          : 'Snoozed';
    } else if (status == DoseStatus.pending && isOverdue) {
      effectiveColor = AppTheme.statusSkipped;
      label = 'Overdue';
    } else {
      effectiveColor = color;
      label = status.label;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: effectiveColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
