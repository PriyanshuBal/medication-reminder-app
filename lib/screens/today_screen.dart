import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/dose_log.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/adherence_ring.dart';
import '../widgets/dose_card.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onAddMedication});

  final VoidCallback onAddMedication;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final selectedDate = controller.selectedDate;
    final doses = controller.getDosesForDate(selectedDate);
    final summary = controller.getSummaryForDate(selectedDate);
    final streak = controller.currentStreak;
    final lowStock = controller.lowStockMedications;
    final isToday = DateUtils.isSameDay(selectedDate, DateTime.now());

    // Group doses by time-of-day period.
    final periods = ['Morning', 'Afternoon', 'Evening', 'Night'];
    final grouped = <String, List<ScheduledDose>>{
      for (final p in periods) p: [],
    };
    for (final dose in doses) {
      grouped[dose.doseTime.dayPeriodLabel]?.add(dose);
    }

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                DateFormat('EEEE, MMM d').format(selectedDate),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Notification settings',
              onPressed: () => _showNotificationSheet(context, controller),
              icon: Icon(
                controller.isNotificationPermissionGranted
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_outlined,
                color: controller.isNotificationPermissionGranted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (streak > 0)
              Container(
                margin: const EdgeInsets.only(right: 16),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.statusSnoozed.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: AppTheme.statusSnoozed,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$streak day${streak == 1 ? '' : 's'}',
                      style: const TextStyle(
                        color: AppTheme.statusSnoozed,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _WeekStrip(
              selectedDate: selectedDate,
              onSelectDate: controller.selectDate,
              controller: controller,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _DailyProgressCard(
              taken: summary.takenCount,
              skipped: summary.skippedCount,
              total: summary.totalScheduled,
              progress: summary.rate,
              isToday: isToday,
            ),
          ),
        ),
        if (lowStock.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.lowStockAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.lowStockAmber.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_rounded,
                      color: AppTheme.lowStockAmber,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lowStock.length == 1
                            ? '${lowStock.first.name} is running low (${lowStock.first.stockCount} left)'
                            : '${lowStock.length} medications are running low on stock',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (doses.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.medication_liquid_rounded,
                      size: 56,
                      color: theme.colorScheme.primary.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No doses scheduled',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isToday
                          ? 'Add a medication to start tracking your daily schedule.'
                          : 'There are no active medications scheduled for this day.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: onAddMedication,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add Medication'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else ...[
          for (final period in periods)
            if (grouped[period]!.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: Row(
                    children: [
                      Icon(
                        _periodIcon(period),
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        period,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${grouped[period]!.where((d) => d.status == DoseStatus.taken).length}/${grouped[period]!.length}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.separated(
                  itemCount: grouped[period]!.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final dose = grouped[period]![index];
                    return DoseCard(
                      dose: dose,
                      onTake: () {
                        controller.logDoseStatus(dose, DoseStatus.taken);
                        _showSnack(
                          context,
                          'Marked ${dose.medication.name} as taken',
                        );
                      },
                      onSkip: () {
                        controller.logDoseStatus(dose, DoseStatus.skipped);
                        _showSnack(
                          context,
                          'Skipped ${dose.medication.name}',
                        );
                      },
                      onSnooze: () => _showSnoozeSheet(context, controller, dose),
                      onUndo: () {
                        controller.logDoseStatus(dose, DoseStatus.pending);
                      },
                    );
                  },
                ),
              ),
            ],
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ],
    );
  }

  IconData _periodIcon(String period) {
    return switch (period) {
      'Morning' => Icons.wb_sunny_outlined,
      'Afternoon' => Icons.light_mode_outlined,
      'Evening' => Icons.wb_twilight_rounded,
      _ => Icons.nights_stay_outlined,
    };
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _showNotificationSheet(
    BuildContext context,
    MedicationController controller,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final supported = !kIsWeb || controller.isWebNotificationsSupported;
        final granted = supported && controller.isNotificationPermissionGranted;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      !supported
                          ? Icons.info_outline_rounded
                          : granted
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_off_outlined,
                      color: !supported
                          ? AppTheme.lowStockAmber
                          : granted
                              ? AppTheme.statusTaken
                              : AppTheme.statusSnoozed,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        !supported
                            ? 'Browser notifications unavailable'
                            : granted
                                ? 'Notifications enabled'
                                : 'Enable notifications',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  !supported
                      ? 'This browser context does not expose the Notification API (window.Notification is undefined). Open the app on http://localhost or https:// in a standard Chrome tab, or run on Android/iOS for native alarms.'
                      : kIsWeb
                          ? 'Chrome delivers scheduled medication and snooze reminders while this tab remains open. Browsers do not support OS-level background alarms when the tab is closed.'
                          : 'Allow notifications so your device can alert you at each scheduled dose time.',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
                if (supported) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (!granted)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              final ok = await controller
                                  .requestNotificationPermission();
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              _showSnack(
                                context,
                                ok
                                    ? 'Notifications enabled!'
                                    : 'Permission blocked. Allow notifications in Chrome site settings.',
                              );
                            },
                            icon: const Icon(
                              Icons.notifications_rounded,
                              size: 18,
                            ),
                            label: const Text('Allow Notifications'),
                          ),
                        )
                      else
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              final sent =
                                  await controller.sendTestNotification();
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              _showSnack(
                                context,
                                sent
                                    ? 'Test notification sent!'
                                    : 'Could not display notification. Check Chrome site settings.',
                              );
                            },
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: const Text('Send Test Notification'),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSnoozeSheet(
    BuildContext context,
    MedicationController controller,
    ScheduledDose dose,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Snooze ${dose.medication.name}',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose how long to delay this reminder.',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final mins in [10, 15, 30, 60])
                      ActionChip(
                        avatar: const Icon(Icons.snooze_rounded, size: 18),
                        label: Text(
                          mins == 60 ? '1 hour' : '$mins min',
                        ),
                        onPressed: () {
                          controller.logDoseStatus(
                            dose,
                            DoseStatus.snoozed,
                            snoozeDuration: Duration(minutes: mins),
                          );
                          Navigator.of(ctx).pop();
                          _showSnack(
                            context,
                            'Snoozed ${dose.medication.name} for ${mins == 60 ? '1 hour' : '$mins min'}',
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.selectedDate,
    required this.onSelectDate,
    required this.controller,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final MedicationController controller;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = List.generate(7, (i) => today.subtract(Duration(days: 5 - i)));
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final date in days)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _DayPill(
                date: date,
                isSelected: DateUtils.isSameDay(date, selectedDate),
                isToday: DateUtils.isSameDay(date, today),
                summary: controller.getSummaryForDate(date),
                onTap: () => onSelectDate(date),
                theme: theme,
              ),
            ),
          ),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.summary,
    required this.onTap,
    required this.theme,
  });

  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final DayAdherenceSummary summary;
  final VoidCallback onTap;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    if (!summary.hasDoses) {
      dotColor = Colors.transparent;
    } else if (summary.isPerfect) {
      dotColor = isSelected ? Colors.white : AppTheme.statusTaken;
    } else if (summary.takenCount > 0) {
      dotColor = isSelected ? Colors.white70 : AppTheme.statusSnoozed;
    } else {
      dotColor = isSelected
          ? Colors.white54
          : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35);
    }

    return Material(
      color: isSelected
          ? theme.colorScheme.primary
          : theme.cardTheme.color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: isToday && !isSelected
                ? Border.all(color: theme.colorScheme.primary, width: 1.4)
                : Border.all(
                    color: isSelected
                        ? Colors.transparent
                        : theme.colorScheme.onSurface.withValues(alpha: 0.06),
                  ),
          ),
          child: Column(
            children: [
              Text(
                DateFormat('E').format(date).substring(0, 1),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.85)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyProgressCard extends StatelessWidget {
  const _DailyProgressCard({
    required this.taken,
    required this.skipped,
    required this.total,
    required this.progress,
    required this.isToday,
  });

  final int taken;
  final int skipped;
  final int total;
  final double progress;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending = (total - taken - skipped).clamp(0, total);
    final headline = total == 0
        ? 'Rest day'
        : taken == total
            ? 'All done!'
            : isToday
                ? '$pending dose${pending == 1 ? '' : 's'} remaining'
                : '$taken of $total taken';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            AdherenceRing(
              progress: progress,
              size: 78,
              strokeWidth: 8,
              progressColor: total > 0 && taken == total
                  ? AppTheme.statusTaken
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    total == 0
                        ? 'No active doses scheduled.'
                        : '$taken taken • $pending pending • $skipped skipped',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
