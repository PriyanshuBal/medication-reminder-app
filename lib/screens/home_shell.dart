import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

    final screens = [
      TodayScreen(onAddMedication: () => _openForm()),
      MedicationsScreen(
        onAddMedication: () => _openForm(),
        onEditMedication: (med) => _openForm(existing: med),
      ),
      const HistoryScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: HudGridBackground(
        child: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _selectedIndex,
            children: screens,
          ),
        ),
      ),
      floatingActionButton: _selectedIndex == 2
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _HudFab(onPressed: () => _openForm()),
            ),
      bottomNavigationBar: _FuturisticNavBar(
        selectedIndex: _selectedIndex,
        onSelect: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class _HudFab extends StatelessWidget {
  const _HudFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;

    return HudReactiveTap(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [AppTheme.cyanAccent, AppTheme.neonBlue]
                : [AppTheme.lightCyanAccent, AppTheme.lightBlue],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.3),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: isDark ? 0.38 : 0.28),
              blurRadius: isDark ? 18 : 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_rounded,
              size: 20,
              color: isDark ? const Color(0xFF041318) : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              'ADD MED',
              style: AppTheme.hudLabelStyle(
                context,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? const Color(0xFF041318) : Colors.white,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FuturisticNavBar extends StatelessWidget {
  const _FuturisticNavBar({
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

    const items = [
      (icon: Icons.today_outlined, active: Icons.today_rounded, label: 'TODAY'),
      (
        icon: Icons.medication_outlined,
        active: Icons.medication_rounded,
        label: 'MEDS',
      ),
      (
        icon: Icons.calendar_month_outlined,
        active: Icons.calendar_month_rounded,
        label: 'HISTORY',
      ),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.darkCard.withValues(alpha: 0.78)
                    : AppTheme.lightCard.withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.28 : 0.22),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.45)
                        : const Color(0xFF0F1B29).withValues(alpha: 0.1),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavBarItem(
                        icon: i == selectedIndex
                            ? items[i].active
                            : items[i].icon,
                        label: items[i].label,
                        isSelected: i == selectedIndex,
                        accent: accent,
                        isDark: isDark,
                        onTap: () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inactiveColor = theme.colorScheme.onSurfaceVariant;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: isDark ? 0.16 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? accent.withValues(alpha: isDark ? 0.45 : 0.35)
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: isSelected ? accent : inactiveColor,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTheme.hudLabelStyle(
                context,
                fontSize: 9.2,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? accent : inactiveColor,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
