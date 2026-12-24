import 'package:flutter/material.dart';
import '../layout/adaptive_layout.dart';
import '../models/dose_log.dart';
import '../models/schedule.dart';
import '../theme/app_theme.dart';
import 'hud_components.dart';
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

  Color _statusColor(DoseStatus status, bool isDark) {
    return switch (status) {
      DoseStatus.taken =>
        isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight,
      DoseStatus.skipped => AppTheme.statusSkipped,
      DoseStatus.snoozed => AppTheme.statusSnoozed,
      DoseStatus.pending => AppTheme.statusPending,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final med = dose.medication;
    final status = dose.status;
    final isResolved =
        status == DoseStatus.taken || status == DoseStatus.skipped;
    final statusColor = _statusColor(status, isDark);
    final accent = status == DoseStatus.taken
        ? statusColor
        : status == DoseStatus.skipped
            ? AppTheme.statusSkipped
            : med.color;

    return GlassHudCard(
      padding: EdgeInsets.zero,
      accentColor: accent,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thin glowing left protocol indicator bar.
            Container(
              width: 3.5,
              decoration: BoxDecoration(
                color: accent,
                boxShadow: isDark
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.55),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MedicationIcon(
                          form: med.form,
                          color: med.color,
                          size: 46,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      med.name,
                                      softWrap: true,
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        decoration: status == DoseStatus.skipped
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _StatusBadge(
                                    status: status,
                                    color: statusColor,
                                    isOverdue: dose.isOverdue,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${med.dosageLabel}  •  ${med.form.label}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (med.instructions.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  med.instructions,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13.5,
                                        color: dose.isOverdue
                                            ? AppTheme.statusSkipped
                                            : theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        dose.doseTime.toFormattedString(),
                                        style: AppTheme.monoStyle(
                                          context,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: dose.isOverdue
                                              ? AppTheme.statusSkipped
                                              : theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (med.mealRelation != MealRelation.none)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.secondary
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: theme.colorScheme.secondary
                                              .withValues(alpha: 0.35),
                                          width: 0.7,
                                        ),
                                      ),
                                      child: Text(
                                        med.mealRelation.label.toUpperCase(),
                                        style: AppTheme.hudLabelStyle(
                                          context,
                                          fontSize: 8.6,
                                          color: theme.colorScheme.secondary,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                  if (med.isLowStock)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          size: 13.5,
                                          color: AppTheme.lowStockAmber,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${med.stockCount} LEFT',
                                          style: AppTheme.hudLabelStyle(
                                            context,
                                            fontSize: 10,
                                            color: AppTheme.lowStockAmber,
                                          ),
                                        ),
                                      ],
                                    ),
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
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  status == DoseStatus.taken
                                      ? Icons.verified_rounded
                                      : Icons.cancel_rounded,
                                  size: 15,
                                  color: statusColor,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    status == DoseStatus.taken
                                        ? 'LOGGED // TAKEN'
                                        : 'LOGGED // SKIPPED',
                                    softWrap: true,
                                    style: AppTheme.hudLabelStyle(
                                      context,
                                      fontSize: 10.5,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            AdaptiveFocusHover(
                              child: TextButton.icon(
                                onPressed: onUndo,
                                icon: const Icon(Icons.undo_rounded, size: 15),
                                label: const Text('UNDO'),
                                style: TextButton.styleFrom(
                                  minimumSize: Size(
                                    minTapTargetForPlatform(context),
                                    minTapTargetForPlatform(context),
                                  ),
                                  textStyle: AppTheme.hudLabelStyle(
                                    context,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: AdaptiveFocusHover(
                                child: HudReactiveTap(
                                  child: FilledButton.icon(
                                    onPressed: onTake,
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 17,
                                    ),
                                    label: const Text(
                                      'TAKE DOSE',
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                    style: FilledButton.styleFrom(
                                      minimumSize: Size(
                                        minTapTargetForPlatform(context),
                                        minTapTargetForPlatform(context),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 8,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AdaptiveFocusHover(
                                child: OutlinedButton(
                                  onPressed: onSnooze,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: Size(
                                      minTapTargetForPlatform(context),
                                      minTapTargetForPlatform(context),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 6,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  child: const Text(
                                    'SNOOZE',
                                    softWrap: true,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AdaptiveFocusHover(
                              child: IconButton.outlined(
                                tooltip: 'Skip dose',
                                onPressed: onSkip,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                style: IconButton.styleFrom(
                                  minimumSize: Size(
                                    minTapTargetForPlatform(context),
                                    minTapTargetForPlatform(context),
                                  ),
                                  foregroundColor: AppTheme.statusSkipped,
                                  side: BorderSide(
                                    color: AppTheme.statusSkipped
                                        .withValues(alpha: 0.42),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            ),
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
  });

  final DoseStatus status;
  final Color color;
  final bool isOverdue;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color effectiveColor;

    if (status == DoseStatus.snoozed) {
      effectiveColor = AppTheme.statusSnoozed;
      label = 'SNOOZED';
    } else if (status == DoseStatus.pending && isOverdue) {
      effectiveColor = AppTheme.statusSkipped;
      label = 'OVERDUE';
    } else {
      effectiveColor = color;
      label = status.label.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: AppTheme.hudLabelStyle(
          context,
          fontSize: 9.2,
          color: effectiveColor,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}
