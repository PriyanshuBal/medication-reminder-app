import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../providers/medication_controller.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import 'history_screen.dart';
import 'medication_form_screen.dart';
import 'medications_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    NotificationService.instance.onNotificationTap = _handleNotificationTap;
    NotificationService.instance.onAlarmTakeAction = _handleAlarmTakeAction;
    NotificationService.instance.onAlarmSnoozeAction = _handleAlarmSnoozeAction;
  }

  @override
  void dispose() {
    if (NotificationService.instance.onNotificationTap ==
        _handleNotificationTap) {
      NotificationService.instance.onNotificationTap = null;
    }
    if (NotificationService.instance.onAlarmTakeAction ==
        _handleAlarmTakeAction) {
      NotificationService.instance.onAlarmTakeAction = null;
    }
    if (NotificationService.instance.onAlarmSnoozeAction ==
        _handleAlarmSnoozeAction) {
      NotificationService.instance.onAlarmSnoozeAction = null;
    }
    super.dispose();
  }

  void _handleAlarmTakeAction(String medicationId) {
    if (!mounted) return;
    final controller = context.read<MedicationController>();
    final todayDoses = controller.getDosesForDate(DateTime.now());
    final pending = todayDoses
        .where(
          (d) =>
              d.medication.id == medicationId &&
              d.status != DoseStatus.taken &&
              d.status != DoseStatus.skipped,
        )
        .firstOrNull;
    if (pending != null) {
      controller.logDoseStatus(pending, DoseStatus.taken);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged ${pending.medication.name} as taken.')),
      );
    }
  }

  void _handleAlarmSnoozeAction(String medicationId) {
    if (!mounted) return;
    final controller = context.read<MedicationController>();
    final todayDoses = controller.getDosesForDate(DateTime.now());
    final pending = todayDoses
        .where(
          (d) =>
              d.medication.id == medicationId &&
              d.status != DoseStatus.taken &&
              d.status != DoseStatus.skipped,
        )
        .firstOrNull;
    if (pending != null) {
      controller.logDoseStatus(
        pending,
        DoseStatus.snoozed,
        snoozeDuration: const Duration(minutes: 10),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Snoozed ${pending.medication.name} for 10 min.'),
        ),
      );
    }
  }

  void _handleNotificationTap(String medicationId) {
    if (!mounted) return;
    final controller = context.read<MedicationController>();
    final med = controller.medications
        .where((m) => m.id == medicationId)
        .firstOrNull;
    if (med != null) {
      setState(() => _selectedIndex = 1);
      _openForm(existing: med);
    } else {
      setState(() => _selectedIndex = 0);
    }
  }

  void _openForm({Medication? existing}) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, animation, _) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.05),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: MedicationFormScreen(existing: existing),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<MedicationController, bool>(
      (c) => c.isLoading,
    );

    if (isLoading) {
      return const Scaffold(
        body: HudGridBackground(
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final sizeClass = windowSizeClassOf(context);
    final screens = [
      TodayScreen(onAddMedication: () => _openForm()),
      MedicationsScreen(
        onAddMedication: () => _openForm(),
        onEditMedication: (med) => _openForm(existing: med),
      ),
      const HistoryScreen(),
    ];

    final bodyStack = IndexedStack(
      index: _selectedIndex,
      children: screens,
    );

    // Compact: Material 3 bottom NavigationBar.
    if (sizeClass == WindowSizeClass.compact) {
      return Scaffold(
        body: HudGridBackground(
          child: SafeArea(
            bottom: false,
            child: bodyStack,
          ),
        ),
        bottomNavigationBar: _AdaptiveBottomBar(
          selectedIndex: _selectedIndex,
          onSelect: (index) => setState(() => _selectedIndex = index),
        ),
      );
    }

    // Medium (collapsed) & Expanded (extended) Material 3 NavigationRail.
    final isExtended = sizeClass == WindowSizeClass.expanded;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;

    return Scaffold(
      body: HudGridBackground(
        child: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                extended: isExtended,
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) =>
                    setState(() => _selectedIndex = index),
                backgroundColor: isDark
                    ? AppTheme.darkCard.withValues(alpha: 0.85)
                    : AppTheme.lightCard.withValues(alpha: 0.92),
                indicatorColor:
                    accent.withValues(alpha: isDark ? 0.18 : 0.14),
                selectedIconTheme: IconThemeData(color: accent),
                unselectedIconTheme: IconThemeData(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                selectedLabelTextStyle: AppTheme.hudLabelStyle(
                  context,
                  fontSize: 10.5,
                  color: accent,
                  letterSpacing: 1.2,
                ),
                unselectedLabelTextStyle: AppTheme.hudLabelStyle(
                  context,
                  fontSize: 10.5,
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
                labelType: isExtended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.selected,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BreathingGlowDot(color: accent, size: 8),
                      if (isExtended) ...[
                        const SizedBox(width: 10),
                        Text(
                          'MEDCORE',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 12,
                            color: accent,
                            letterSpacing: 1.6,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                destinations: [
                  for (final dest in adaptiveDestinations)
                    NavigationRailDestination(
                      icon: Icon(dest.icon),
                      selectedIcon: Icon(dest.selectedIcon),
                      label: Text(dest.label),
                    ),
                ],
              ),
              VerticalDivider(
                width: 1,
                color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
              ),
              Expanded(child: bodyStack),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdaptiveBottomBar extends StatelessWidget {
  const _AdaptiveBottomBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;

    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelect,
      backgroundColor: isDark
          ? AppTheme.darkCard.withValues(alpha: 0.92)
          : AppTheme.lightCard.withValues(alpha: 0.96),
      indicatorColor: accent.withValues(alpha: isDark ? 0.18 : 0.14),
      surfaceTintColor: Colors.transparent,
      destinations: [
        for (final dest in adaptiveDestinations)
          NavigationDestination(
            icon: Icon(dest.icon),
            selectedIcon: Icon(dest.selectedIcon, color: accent),
            label: dest.label,
          ),
      ],
    );
  }
}
