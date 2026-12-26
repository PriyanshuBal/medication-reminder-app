import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/dose_log.dart';
import '../providers/medication_controller.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adherence_ring.dart';
import '../widgets/dose_card.dart';
import '../widgets/hud_components.dart';
import '../widgets/update_banner.dart';
import 'auth_screen.dart';
import 'medication_form_screen.dart';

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
    final isDark = theme.brightness == Brightness.dark;
    final selectedDate = controller.selectedDate;
    final doses = controller.getDosesForDate(selectedDate);
    final summary = controller.getSummaryForDate(selectedDate);
    final streak = controller.currentStreak;
    final lowStock = controller.lowStockMedications;
    final isToday = DateUtils.isSameDay(selectedDate, DateTime.now());

    final sizeClass = windowSizeClassOf(context);
    final isTwoColumn = sizeClass != WindowSizeClass.compact;
    final compactHeight = AdaptiveBreakpoints.isCompactHeight(context);

    final periods = ['Morning', 'Afternoon', 'Evening', 'Night'];
    final grouped = <String, List<ScheduledDose>>{
      for (final p in periods) p: [],
    };
    for (final dose in doses) {
      grouped[dose.doseTime.dayPeriodLabel]?.add(dose);
    }

    return AdaptiveContentContainer(
      maxWidth: AdaptiveBreakpoints.dashboardMaxWidth,
      child: RefreshIndicator(
        color: theme.colorScheme.primary,
        onRefresh: () => controller.fullSync(),
        child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              compactHeight ? 6 : 12,
              12,
              compactHeight ? 4 : 8,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          BreathingGlowDot(
                            color: theme.colorScheme.primary,
                            size: 6,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              DateFormat('EEEE, MMM d').format(selectedDate),
                              style: AppTheme.hudLabelStyle(
                                context,
                                fontSize: 10,
                                color: theme.colorScheme.primary,
                                letterSpacing: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _greeting(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                // User Account & Cloud Sync button
                IconButton(
                  tooltip: 'Account & cloud sync',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AuthScreen(),
                    ),
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary
                        .withValues(alpha: isDark ? 0.12 : 0.08),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    controller.authUserEmail != null
                        ? Icons.verified_user_rounded
                        : Icons.person_outline_rounded,
                    size: 19,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                // Light / Dark Mode toggle
                IconButton(
                  tooltip:
                      isDark ? 'Switch to light mode' : 'Switch to dark mode',
                  onPressed: controller.toggleThemeMode,
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary
                        .withValues(alpha: isDark ? 0.12 : 0.08),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      key: ValueKey(isDark),
                      size: 19,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Notification bell
                IconButton(
                  tooltip: 'Notification settings',
                  onPressed: () => _showNotificationSheet(context, controller),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary
                        .withValues(alpha: isDark ? 0.12 : 0.08),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    controller.isNotificationPermissionGranted
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                    size: 19,
                    color: controller.isNotificationPermissionGranted
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        // In-app update notification banner (visible only when a newer signed release exists).
        const SliverToBoxAdapter(child: UpdateBanner()),
        // Responsive 7-day HUD week strip (Monday..Sunday, zero clipping on narrow Android screens).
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
          child: AnimatedHudEntrance(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _DailyProgressCard(
                taken: summary.takenCount,
                skipped: summary.skippedCount,
                total: summary.totalScheduled,
                progress: summary.rate,
                isToday: isToday,
                streak: streak,
              ),
            ),
          ),
        ),
        if (lowStock.isNotEmpty)
          SliverToBoxAdapter(
            child: AnimatedHudEntrance(
              delayMs: 80,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: GlassHudCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  accentColor: AppTheme.lowStockAmber,
                  borderRadius: 14,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppTheme.lowStockAmber,
                        size: 19,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          lowStock.length == 1
                              ? 'Low stock: ${lowStock.first.name} (${lowStock.first.stockCount} left)'
                              : 'Low stock: ${lowStock.length} medications need refill',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 10.2,
                            color: AppTheme.lowStockAmber,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (doses.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 32, 32, 120),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.medication_liquid_rounded,
                      size: 56,
                      color: theme.colorScheme.primary.withValues(alpha: 0.45),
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
                          ? 'Add a medication to initialize your daily protocol.'
                          : 'No active doses are assigned to this cycle.',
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
                        label: const Text('ADD MEDICATION'),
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
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: HudSectionHeader(
                    title: '$period Protocol',
                    icon: _periodIcon(period),
                    counter:
                        '${grouped[period]!.where((d) => d.status == DoseStatus.taken).length.toString().padLeft(2, '0')}/${grouped[period]!.length.toString().padLeft(2, '0')}',
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: isTwoColumn
                    ? SliverList.separated(
                        itemCount: (grouped[period]!.length / 2).ceil(),
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, rowIndex) {
                          final leftIndex = rowIndex * 2;
                          final rightIndex = leftIndex + 1;
                          final items = grouped[period]!;
                          final left = items[leftIndex];
                          final right =
                              rightIndex < items.length ? items[rightIndex] : null;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: DoseCard(
                                  dose: left,
                                  onTake: () {
                                    controller.logDoseStatus(
                                      left,
                                      DoseStatus.taken,
                                    );
                                    _showSnack(
                                      context,
                                      'Logged ${left.medication.name} as taken',
                                    );
                                  },
                                  onSkip: () {
                                    controller.logDoseStatus(
                                      left,
                                      DoseStatus.skipped,
                                    );
                                    _showSnack(
                                      context,
                                      'Skipped ${left.medication.name}',
                                    );
                                  },
                                  onSnooze: () =>
                                      _showSnoozeSheet(context, controller, left),
                                  onUndo: () {
                                    controller.logDoseStatus(
                                      left,
                                      DoseStatus.pending,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: right == null
                                    ? const SizedBox.shrink()
                                    : DoseCard(
                                        dose: right,
                                        onTake: () {
                                          controller.logDoseStatus(
                                            right,
                                            DoseStatus.taken,
                                          );
                                          _showSnack(
                                            context,
                                            'Logged ${right.medication.name} as taken',
                                          );
                                        },
                                        onSkip: () {
                                          controller.logDoseStatus(
                                            right,
                                            DoseStatus.skipped,
                                          );
                                          _showSnack(
                                            context,
                                            'Skipped ${right.medication.name}',
                                          );
                                        },
                                        onSnooze: () => _showSnoozeSheet(
                                          context,
                                          controller,
                                          right,
                                        ),
                                        onUndo: () {
                                          controller.logDoseStatus(
                                            right,
                                            DoseStatus.pending,
                                          );
                                        },
                                      ),
                              ),
                            ],
                          );
                        },
                      )
                    : SliverList.separated(
                        itemCount: grouped[period]!.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final dose = grouped[period]![index];
                          return AnimatedHudEntrance(
                            delayMs: index * 60,
                            child: _SwipeableProtocolCard(
                              dose: dose,
                              onEdit: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => MedicationFormScreen(
                                    existing: dose.medication,
                                  ),
                                ),
                              ),
                              onDelete: () => _confirmDeleteDoseMed(
                                context,
                                controller,
                                dose,
                              ),
                              child: DoseCard(
                                dose: dose,
                                onTake: () {
                                  controller.logDoseStatus(
                                    dose,
                                    DoseStatus.taken,
                                  );
                                  _showSnack(
                                    context,
                                    'Logged ${dose.medication.name} as taken',
                                  );
                                },
                                onSkip: () {
                                  controller.logDoseStatus(
                                    dose,
                                    DoseStatus.skipped,
                                  );
                                  _showSnack(
                                    context,
                                    'Skipped ${dose.medication.name}',
                                  );
                                },
                                onSnooze: () =>
                                    _showSnoozeSheet(context, controller, dose),
                                onUndo: () {
                                  controller.logDoseStatus(
                                    dose,
                                    DoseStatus.pending,
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ],
      ),
      ),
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

  void _confirmDeleteDoseMed(
    BuildContext context,
    MedicationController controller,
    ScheduledDose dose,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${dose.medication.name}?'),
        content: const Text(
          'This removes the medication and cancels its scheduled reminders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.statusSkipped,
            ),
            onPressed: () {
              controller.deleteMedication(dose.medication.id);
              Navigator.of(ctx).pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _showNotificationSheet(
    BuildContext context,
    MedicationController controller,
  ) {
    showAdaptiveModal<void>(
      context: context,
      builder: (ctx) {
        return FutureBuilder<(AlarmPermissionStatus, int)>(
          future: Future.wait([
            controller.getAlarmPermissionStatus(),
            controller.getPendingAlarmCount(),
          ]).then(
            (results) => (
              results[0] as AlarmPermissionStatus,
              results[1] as int,
            ),
          ),
          builder: (ctx, snapshot) {
            final supported =
                !kIsWeb || controller.isWebNotificationsSupported;
            final status = snapshot.data?.$1;
            final pendingCount = snapshot.data?.$2 ?? 0;
            final notifOk = status?.notificationsEnabled ??
                controller.isNotificationPermissionGranted;
            final exactOk = kIsWeb ? false : (status?.exactAlarmsAllowed ?? false);
            final tzOffset = DateTime.now().timeZoneOffset;
            final sign = tzOffset.isNegative ? '-' : '+';
            final absMins = tzOffset.inMinutes.abs();
            final tzLabel =
                'UTC$sign${(absMins ~/ 60).toString().padLeft(2, '0')}:${(absMins % 60).toString().padLeft(2, '0')}';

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
                              : notifOk
                                  ? Icons.alarm_on_rounded
                                  : Icons.alarm_off_rounded,
                          color: !supported
                              ? AppTheme.lowStockAmber
                              : notifOk
                                  ? AppTheme.statusTaken
                                  : AppTheme.statusSnoozed,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            !supported
                                ? 'Browser alarms unavailable'
                                : 'Alarm & Sound Settings',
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
                          ? 'Open on http://localhost or https:// in Chrome, or use the Android app for full ringing lock-screen alarms.'
                          : kIsWeb
                              ? 'Chrome plays reminders while this tab stays open. On Android, alarms use the custom looping sound and wake the lock screen.'
                              : 'Uses the dedicated Alarm audio stream with custom looping chime, vibration, lock-screen wake, and TAKEN / SNOOZE actions.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    if (supported && !kIsWeb) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _PermissionChip(
                            label: notifOk
                                ? 'NOTIFICATIONS: ON'
                                : 'NOTIFICATIONS: OFF',
                            ok: notifOk,
                          ),
                          _PermissionChip(
                            label: exactOk
                                ? 'EXACT ALARMS: ON'
                                : 'EXACT ALARMS: OFF',
                            ok: exactOk,
                          ),
                          _PermissionChip(
                            label: 'ACTIVE ALARMS: $pendingCount ($tzLabel)',
                            ok: pendingCount > 0 || controller.activeMedications.isEmpty,
                          ),
                        ],
                      ),
                    ],
                    if (supported) ...[
                      const SizedBox(height: 16),
                      if (!notifOk || (!kIsWeb && !exactOk))
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () async {
                              final ok = await controller
                                  .requestNotificationPermission();
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              _showSnack(
                                context,
                                ok
                                    ? 'Alarm permissions updated!'
                                    : 'Enable Notifications & Alarms in Android Settings.',
                              );
                            },
                            icon: const Icon(
                              Icons.security_rounded,
                              size: 18,
                            ),
                            label: const Text('GRANT ALARM PERMISSIONS'),
                          ),
                        ),
                      if (notifOk) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final scheduled =
                                  await controller.scheduleTestAlarm(
                                delay: const Duration(seconds: 5),
                              );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              _showSnack(
                                context,
                                scheduled
                                    ? 'Alarm rings in 5s — lock your screen to test!'
                                    : 'Could not schedule test alarm.',
                              );
                            },
                            icon: const Icon(Icons.alarm_add_rounded, size: 18),
                            label: const Text('TEST RINGING ALARM (5S)'),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSnoozeSheet(
    BuildContext context,
    MedicationController controller,
    ScheduledDose dose,
  ) {
    showAdaptiveModal<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Snooze ${dose.medication.name}',
                  style: AppTheme.hudLabelStyle(
                    ctx,
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose delay interval for this reminder.',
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
                        avatar: const Icon(Icons.snooze_rounded, size: 17),
                        label: Text(
                          mins == 60 ? '1 HOUR' : '$mins MIN',
                          style: AppTheme.monoStyle(ctx, fontSize: 11.5),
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

/// Fixed Monday–Sunday week strip designed to fit cleanly on all Android widths
/// so Sunday (and every other day) is always fully visible and never clipped.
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
    // Always display a complete Monday → Sunday week containing today.
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final days = List.generate(7, (i) => monday.add(Duration(days: i)));

    return GlassHudCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      borderRadius: 16,
      child: Row(
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _DayPill(
                date: days[i],
                isSelected: DateUtils.isSameDay(days[i], selectedDate),
                isToday: DateUtils.isSameDay(days[i], today),
                summary: controller.getSummaryForDate(days[i]),
                onTap: () => onSelectDate(days[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SwipeableProtocolCard extends StatelessWidget {
  const _SwipeableProtocolCard({
    required this.dose,
    required this.onEdit,
    required this.onDelete,
    required this.child,
  });

  final ScheduledDose dose;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Dismissible(
      key: ValueKey('dose_swipe_${dose.id}'),
      direction: DismissDirection.horizontal,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_rounded, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Edit',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppTheme.statusSkipped,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_rounded, color: Colors.white),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onEdit();
        } else if (direction == DismissDirection.endToStart) {
          onDelete();
        }
        return false;
      },
      child: child,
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
  });

  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final DayAdherenceSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final isSunday = date.weekday == DateTime.sunday;
    final shortDay = DateFormat('E').format(date).toUpperCase().substring(0, 3);

    final Color dotColor;
    if (!summary.hasDoses) {
      dotColor = Colors.transparent;
    } else if (summary.isPerfect) {
      dotColor = isSelected
          ? (isDark ? const Color(0xFF041318) : Colors.white)
          : (isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight);
    } else if (summary.takenCount > 0) {
      dotColor = isSelected
          ? (isDark ? const Color(0xFF041318) : Colors.white)
          : AppTheme.statusSnoozed;
    } else {
      dotColor = isSelected
          ? (isDark ? const Color(0xFF041318).withValues(alpha: 0.6) : Colors.white70)
          : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45);
    }

    final fgColor = isSelected
        ? (isDark ? const Color(0xFF041318) : Colors.white)
        : isSunday
            ? (isDark ? AppTheme.cyberPurple : AppTheme.lightPurple)
            : theme.colorScheme.onSurface;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected
              ? accent
              : isToday
                  ? accent.withValues(alpha: isDark ? 0.12 : 0.1)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? accent
                : isToday
                    ? accent.withValues(alpha: 0.55)
                    : Colors.transparent,
            width: isToday && !isSelected ? 1.2 : 1,
          ),
          boxShadow: isSelected && isDark
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortDay,
                maxLines: 1,
                style: AppTheme.hudLabelStyle(
                  context,
                  fontSize: 9.2,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? fgColor.withValues(alpha: 0.85)
                      : isSunday
                          ? fgColor
                          : theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${date.day}',
                maxLines: 1,
                style: AppTheme.monoStyle(
                  context,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: fgColor,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: 5.5,
                height: 5.5,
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
    required this.streak,
  });

  final int taken;
  final int skipped;
  final int total;
  final double progress;
  final bool isToday;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pending = (total - taken - skipped).clamp(0, total);
    final isComplete = total > 0 && taken == total;
    final accent = isComplete
        ? (isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight)
        : theme.colorScheme.primary;
    final headline = total == 0
        ? 'Rest Cycle'
        : isComplete
            ? 'Protocol Complete'
            : isToday
                ? '$pending dose${pending == 1 ? '' : 's'} remaining'
                : '$taken of $total logged';

    return GlassHudCard(
      padding: const EdgeInsets.all(16),
      accentColor: accent,
      showCornerTicks: true,
      child: Row(
        children: [
          AdherenceRing(
            progress: progress,
            size: 86,
            strokeWidth: 7.5,
            progressColor: accent,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      "Today's Progress",
                      style: AppTheme.hudLabelStyle(
                        context,
                        fontSize: 9.5,
                        color: accent,
                        letterSpacing: 1.3,
                      ),
                    ),
                    if (streak > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color:
                              AppTheme.statusSnoozed.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                AppTheme.statusSnoozed.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 13,
                              color: AppTheme.statusSnoozed,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${streak}D',
                              style: AppTheme.monoStyle(
                                context,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.statusSnoozed,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  headline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _TelemetryMetric(
                      label: 'TAKEN',
                      value: taken.toString().padLeft(2, '0'),
                      color: isDark
                          ? AppTheme.statusTaken
                          : AppTheme.statusTakenLight,
                    ),
                    _TelemetryMetric(
                      label: 'PENDING',
                      value: pending.toString().padLeft(2, '0'),
                      color: theme.colorScheme.primary,
                    ),
                    _TelemetryMetric(
                      label: 'SKIPPED',
                      value: skipped.toString().padLeft(2, '0'),
                      color: AppTheme.statusSkipped,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionChip extends StatelessWidget {
  const _PermissionChip({required this.label, required this.ok});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppTheme.statusTaken : AppTheme.statusSnoozed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: AppTheme.hudLabelStyle(context, fontSize: 9.2, color: color),
      ),
    );
  }
}

class _TelemetryMetric extends StatelessWidget {
  const _TelemetryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTheme.monoStyle(
            context,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          style: AppTheme.hudLabelStyle(
            context,
            fontSize: 8.5,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}
