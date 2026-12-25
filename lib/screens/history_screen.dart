import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/dose_log.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/adherence_ring.dart';
import '../widgets/dose_card.dart';
import '../widgets/hud_components.dart';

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
    final isDark = theme.brightness == Brightness.dark;
    final isExpanded = windowSizeClassOf(context) == WindowSizeClass.expanded;
    final hinge = AdaptiveBreakpoints.verticalHingeBoundsOf(context);
    final minTapTarget = minTapTargetForPlatform(context);
    final adherenceRate = controller.getAdherenceRate(days: 30);
    final currentStreak = controller.currentStreak;
    final bestStreak = controller.bestStreak;
    final totalTaken = controller.totalTakenCount;
    final focusedDoses = controller.getDosesForDate(_focusedDay);
    final ringColor = adherenceRate >= 0.8
        ? (isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight)
        : adherenceRate >= 0.5
            ? AppTheme.statusSnoozed
            : AppTheme.statusSkipped;

    final adherenceCard = GlassHudCard(
      padding: const EdgeInsets.all(16),
      accentColor: ringColor,
      showCornerTicks: true,
      child: Row(
        children: [
          AdherenceRing(
            progress: adherenceRate,
            size: 90,
            strokeWidth: 8,
            progressColor: ringColor,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADHERENCE INDEX',
                  style: AppTheme.hudLabelStyle(
                    context,
                    fontSize: 9.8,
                    color: ringColor,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  children: [
                    _MiniStat(
                      label: 'STREAK',
                      value: '${currentStreak}D',
                      icon: Icons.local_fire_department_rounded,
                      color: AppTheme.statusSnoozed,
                    ),
                    _MiniStat(
                      label: 'BEST',
                      value: '${bestStreak}D',
                      icon: Icons.emoji_events_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    _MiniStat(
                      label: 'TAKEN',
                      value: '$totalTaken',
                      icon: Icons.verified_rounded,
                      color: isDark
                          ? AppTheme.statusTaken
                          : AppTheme.statusTakenLight,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final calendarCard = GlassHudCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AdaptiveFocusHover(
                borderRadius: 20,
                child: IconButton(
                  constraints: BoxConstraints(
                    minWidth: minTapTarget,
                    minHeight: minTapTarget,
                  ),
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              ),
              Flexible(
                child: Text(
                  DateFormat('MMMM yyyy')
                      .format(_displayedMonth)
                      .toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AppTheme.hudLabelStyle(
                    context,
                    fontSize: 12.5,
                    color: theme.colorScheme.onSurface,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              AdaptiveFocusHover(
                borderRadius: 20,
                child: IconButton(
                  constraints: BoxConstraints(
                    minWidth: minTapTarget,
                    minHeight: minTapTarget,
                  ),
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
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
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              _LegendDot(
                color: isDark
                    ? AppTheme.statusTaken
                    : AppTheme.statusTakenLight,
                label: 'COMPLETE',
              ),
              const _LegendDot(
                color: AppTheme.statusSnoozed,
                label: 'PARTIAL',
              ),
              const _LegendDot(
                color: AppTheme.statusSkipped,
                label: 'MISSED',
              ),
            ],
          ),
        ],
      ),
    );

    final hingeGap = hinge != null ? hinge.width + 16.0 : 12.0;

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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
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
                          'ANALYTICS // 30-DAY WINDOW',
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
                    'History & Adherence',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            SliverToBoxAdapter(
              child: AnimatedHudEntrance(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: adherenceCard),
                      SizedBox(width: hingeGap),
                      Expanded(flex: 6, child: calendarCard),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: AnimatedHudEntrance(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: adherenceCard,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: AnimatedHudEntrance(
                delayMs: 80,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: calendarCard,
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
              child: HudSectionHeader(
                title: DateFormat('EEEE, MMM d').format(_focusedDay),
                counter: focusedDoses.isEmpty
                    ? '00'
                    : focusedDoses.length.toString().padLeft(2, '0'),
              ),
            ),
          ),
          if (focusedDoses.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                child: GlassHudCard(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'No doses logged on this cycle.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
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
        ),
      ),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTheme.monoStyle(
                context,
                fontSize: 13.5,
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
    final isDark = theme.brightness == Brightness.dark;
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leadingEmpty = firstDay.weekday - 1;
    final today = DateUtils.dateOnly(DateTime.now());
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final cells = <Widget>[
      for (var i = 0; i < weekdays.length; i++)
        Center(
          child: Text(
            weekdays[i],
            style: AppTheme.hudLabelStyle(
              context,
              fontSize: 10,
              color: i == 6
                  ? (isDark ? AppTheme.cyberPurple : AppTheme.lightPurple)
                  : theme.colorScheme.onSurfaceVariant,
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
          isDark,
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
    bool isDark,
  ) {
    final summary = controller.getSummaryForDate(date);
    final isSelected = DateUtils.isSameDay(date, focusedDay);
    final isToday = DateUtils.isSameDay(date, today);
    final isPastOrToday = !date.isAfter(today);

    Color? bgColor;
    Color? borderColor;
    Color textColor = theme.colorScheme.onSurface;

    if (summary.hasDoses && isPastOrToday) {
      if (summary.isPerfect) {
        final c = isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight;
        bgColor = c.withValues(alpha: 0.16);
        borderColor = c.withValues(alpha: 0.35);
        textColor = c;
      } else if (summary.takenCount > 0) {
        bgColor = AppTheme.statusSnoozed.withValues(alpha: 0.18);
        borderColor = AppTheme.statusSnoozed.withValues(alpha: 0.38);
        textColor = AppTheme.statusSnoozed;
      } else if (date.isBefore(today)) {
        bgColor = AppTheme.statusSkipped.withValues(alpha: 0.16);
        borderColor = AppTheme.statusSkipped.withValues(alpha: 0.38);
        textColor = AppTheme.statusSkipped;
      }
    }

    if (isToday && !isSelected) {
      borderColor = theme.colorScheme.primary;
    }

    if (isSelected) {
      bgColor = theme.colorScheme.primary;
      borderColor = theme.colorScheme.primary;
      textColor = isDark ? const Color(0xFF041318) : Colors.white;
    }

    return GestureDetector(
      onTap: () => onSelectDay(date),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: bgColor ?? Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: borderColor != null
              ? Border.all(color: borderColor, width: isToday ? 1.3 : 0.8)
              : null,
          boxShadow: isSelected && isDark
              ? [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.32),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            '${date.day}',
            style: AppTheme.monoStyle(
              context,
              fontSize: 12.5,
              fontWeight: isSelected || summary.hasDoses
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: textColor,
              letterSpacing: 0,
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
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTheme.hudLabelStyle(
            context,
            fontSize: 9,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}
