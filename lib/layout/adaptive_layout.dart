import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'breakpoints.dart';

/// Shared navigation destination descriptor used identically across
/// `NavigationBar` (compact) and `NavigationRail` (medium / expanded).
class AdaptiveDestination {
  const AdaptiveDestination({
    required this.routeName,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String routeName;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Single source of truth for app-level navigation destinations.
const List<AdaptiveDestination> adaptiveDestinations = [
  AdaptiveDestination(
    routeName: '/today',
    label: 'TODAY',
    icon: Icons.today_outlined,
    selectedIcon: Icons.today_rounded,
  ),
  AdaptiveDestination(
    routeName: '/medications',
    label: 'MEDS',
    icon: Icons.medication_outlined,
    selectedIcon: Icons.medication_rounded,
  ),
  AdaptiveDestination(
    routeName: '/history',
    label: 'HISTORY',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
  ),
];

/// Centres screen content inside a maximum width constraint on Medium and
/// Expanded screens so forms and dashboards never stretch awkwardly across
/// wide displays.
class AdaptiveContentContainer extends StatelessWidget {
  const AdaptiveContentContainer({
    super.key,
    required this.child,
    this.maxWidth = AdaptiveBreakpoints.dashboardMaxWidth,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Presents a modal as a bottom sheet on Compact/Medium screens and as a
/// centred dialog (max 560 dp) on Expanded tablet/desktop screens.
Future<T?> showAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final sizeClass = windowSizeClassOf(context);
  if (sizeClass == WindowSizeClass.expanded) {
    final theme = Theme.of(context);
    return showDialog<T>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: theme.bottomSheetTheme.backgroundColor ??
            theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.25),
          ),
        ),
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AdaptiveBreakpoints.dialogMaxWidth,
          ),
          child: builder(dialogContext),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    builder: builder,
  );
}

/// Wraps an interactive widget with pointer hover feedback and a visible
/// keyboard focus ring without altering its action behaviour.
class AdaptiveFocusHover extends StatefulWidget {
  const AdaptiveFocusHover({
    super.key,
    required this.child,
    this.borderRadius = 12,
  });

  final Widget child;
  final double borderRadius;

  @override
  State<AdaptiveFocusHover> createState() => _AdaptiveFocusHoverState();
}

class _AdaptiveFocusHoverState extends State<AdaptiveFocusHover> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return FocusableActionDetector(
      onShowFocusHighlight: (v) {
        if (_focused != v) setState(() => _focused = v);
      },
      onShowHoverHighlight: (v) {
        if (_hovered != v) setState(() => _hovered = v);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          color: _hovered
              ? accent.withValues(alpha: 0.06)
              : Colors.transparent,
          border: _focused
              ? Border.all(color: accent, width: 1.8)
              : Border.all(color: Colors.transparent, width: 1.8),
        ),
        child: widget.child,
      ),
    );
  }
}

/// Minimum tap-target sizing helper respecting iOS (44 pt) and Android (48 dp).
double minTapTargetForPlatform(BuildContext context) {
  return Theme.of(context).platform == TargetPlatform.iOS
      ? AdaptiveBreakpoints.minTapTargetIos
      : AdaptiveBreakpoints.minTapTargetAndroid;
}

/// Text style helper ensuring tabular monospace metrics scale cleanly.
TextStyle adaptiveHudLabel(BuildContext context, {Color? color}) {
  return AppTheme.hudLabelStyle(context, fontSize: 10, color: color);
}
