import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/dose_log.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/adherence_ring.dart';
import '../widgets/dose_card.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late DateTime _displayedMonth;
  late DateTime _focusedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
    _focusedDay = DateUtils.dateOnly(now);
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth =
          DateTime(_displayedMonth.year, _displayedMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final adherenceRate = controller.getAdherenceRate(days: 30);
    final currentStreak = controller.currentStreak;
    final bestStreak = controller.bestStreak;
    final totalTaken = controller.totalTakenCount;
    final focusedDoses = controller.getDosesForDate(_focusedDay);

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          floating: true,
          title: Text('History & Adherence'),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    AdherenceRing(
                      progress: adherenceRate,
                      size: 86,
                      strokeWidth: 9,
                      progressColor: adherenceRate >= 0.8
                          ? AppTheme.statusTaken
                          : adherenceRate >= 0.5
                              ? AppTheme.statusSnoozed
                              : AppTheme.statusSkipped,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '30-Day Adherence',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 14,
                            runSpacing: 8,
                            children: [
                              _MiniStat(
                                label: 'Current streak',
                                value: '${currentStreak}d',
                                icon: Icons.local_fire_department_rounded,
                                color: AppTheme.statusSnoozed,
                              ),
                              _MiniStat(
                                label: 'Best streak',
                                value: '${bestStreak}d',
                                icon: Icons.emoji_events_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              _MiniStat(
                                label: 'Total taken',
                                value: '$totalTaken',
                                icon: Icons.check_circle_rounded,
                                color: AppTheme.statusTaken,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text(
                          DateFormat('MMMM yyyy').format(_displayedMonth),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _changeMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _CalendarGrid(
                      month: _displayedMonth,
                      focusedDay: _focusedDay,
                      controller: controller,
                      onSelectDay: (day) => setState(() => _focusedDay = day),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LegendDot(
                          color: AppTheme.statusTaken,
                          label: 'All taken',
                        ),
                        SizedBox(width: 14),
                        _LegendDot(
                          color: AppTheme.statusSnoozed,
                          label: 'Partial',
                        ),
                        SizedBox(width: 14),
                        _LegendDot(
                          color: AppTheme.statusSkipped,
                          label: 'Missed',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              DateFormat('EEEE, MMM d').format(_focusedDay),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (focusedDoses.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'No doses scheduled on this day.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            sliver: SliverList.separated(
              itemCount: focusedDoses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final dose = focusedDoses[index];
                return DoseCard(
                  dose: dose,
                  showActions: false,
                  onTake: () =>
                      controller.logDoseStatus(dose, DoseStatus.taken),
                  onSkip: () =>
                      controller.logDoseStatus(dose, DoseStatus.skipped),
                  onSnooze: () {},
                  onUndo: () =>
                      controller.logDoseStatus(dose, DoseStatus.pending),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.month,
    required this.focusedDay,
    required this.controller,
    required this.onSelectDay,
  });

  final DateTime month;
  final DateTime focusedDay;
  final MedicationController controller;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leadingEmpty = firstDay.weekday - 1; // Monday-first grid
    final today = DateUtils.dateOnly(DateTime.now());
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final cells = <Widget>[
      for (final w in weekdays)
        Center(
          child: Text(
            w,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      for (var i = 0; i < leadingEmpty; i++) const SizedBox.shrink(),
      for (var day = 1; day <= daysInMonth; day++)
        _buildDayCell(
          context,
          DateTime(month.year, month.month, day),
          today,
          theme,
        ),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 7,
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      children: cells,
    );
  }

  Widget _buildDayCell(
    BuildContext context,
    DateTime date,
    DateTime today,
    ThemeData theme,
  ) {
    final summary = controller.getSummaryForDate(date);
    final isSelected = DateUtils.isSameDay(date, focusedDay);
    final isPastOrToday = !date.isAfter(today);

    Color? bgColor;
    Color textColor = theme.colorScheme.onSurface;

    if (summary.hasDoses && isPastOrToday) {
      if (summary.isPerfect) {
        bgColor = AppTheme.statusTaken.withValues(alpha: 0.18);
        textColor = AppTheme.statusTaken;
      } else if (summary.takenCount > 0) {
        bgColor = AppTheme.statusSnoozed.withValues(alpha: 0.2);
        textColor = AppTheme.statusSnoozed;
      } else if (date.isBefore(today)) {
        bgColor = AppTheme.statusSkipped.withValues(alpha: 0.16);
        textColor = AppTheme.statusSkipped;
      }
    }

    if (isSelected) {
      bgColor = theme.colorScheme.primary;
      textColor = Colors.white;
    }

    return Material(
      color: bgColor ?? Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => onSelectDay(date),
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Text(
            '${date.day}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected || summary.hasDoses
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
