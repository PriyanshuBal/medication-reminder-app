import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/share_grant.dart';
import '../providers/medication_controller.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adherence_ring.dart';
import '../widgets/hud_components.dart';

/// Read-only caregiver view enforcing the exact [ShareScope] granted by the owner.
class CaregiverViewScreen extends StatefulWidget {
  const CaregiverViewScreen({super.key, required this.grant});

  final ShareGrant grant;

  @override
  State<CaregiverViewScreen> createState() => _CaregiverViewScreenState();
}

class _CaregiverViewScreenState extends State<CaregiverViewScreen> {
  bool _loading = true;
  String? _error;
  List<Medication> _medications = const [];
  List<DoseLog> _doseLogs = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final controller = context.read<MedicationController>();
      final data = await controller.fetchSharedDataForGrant(widget.grant);
      if (!mounted) return;
      setState(() {
        _medications = data.medications;
        _doseLogs = data.doseLogs;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final scope = widget.grant.scope;
    final minTapTarget = minTapTargetForPlatform(context);

    final takenCount =
        _doseLogs.where((l) => l.status == DoseStatus.taken).length;
    final skippedCount =
        _doseLogs.where((l) => l.status == DoseStatus.skipped).length;
    final totalLogged = _doseLogs.length;
    final adherenceRate = totalLogged == 0 ? 0.0 : takenCount / totalLogged;

    final missedLogs = _doseLogs
        .where(
          (l) =>
              l.status == DoseStatus.skipped ||
              (l.status == DoseStatus.pending &&
                  DateTime.now().isAfter(l.scheduledDateTime)),
        )
        .toList()
      ..sort((a, b) => b.scheduledDateTime.compareTo(a.scheduledDateTime));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caregiver View (Read-Only)'),
        actions: [
          AdaptiveFocusHover(
            borderRadius: 20,
            child: IconButton(
              tooltip: 'Refresh shared data',
              constraints: BoxConstraints(
                minWidth: minTapTarget,
                minHeight: minTapTarget,
              ),
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ],
      ),
      body: HudGridBackground(
        child: SafeArea(
          top: false,
          child: AdaptiveContentContainer(
            maxWidth: AdaptiveBreakpoints.listMaxWidth,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: GlassHudCard(
                            accentColor: AppTheme.statusSkipped,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.block_rounded,
                                  color: AppTheme.statusSkipped,
                                  size: 36,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 14),
                                FilledButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('CLOSE'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                        children: [
                          GlassHudCard(
                            accentColor: accent,
                            showCornerTicks: true,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Text(
                                  'GRANTED SCOPE // ${scope.label.toUpperCase()}',
                                  style: AppTheme.hudLabelStyle(
                                    context,
                                    fontSize: 10.5,
                                    color: accent,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.statusTaken
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppTheme.statusTaken
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    'READ-ONLY',
                                    style: AppTheme.hudLabelStyle(
                                      context,
                                      fontSize: 9,
                                      color: isDark
                                          ? AppTheme.statusTaken
                                          : AppTheme.statusTakenLight,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (scope == ShareScope.viewSchedule) ...[
                            HudSectionHeader(
                              title: 'Shared Medication Schedule',
                              counter:
                                  _medications.length.toString().padLeft(2, '0'),
                            ),
                            const SizedBox(height: 10),
                            if (_medications.isEmpty)
                              GlassHudCard(
                                child: Text(
                                  'No active medications shared yet.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              for (final med in _medications) ...[
                                GlassHudCard(
                                  accentColor: med.color,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        med.name,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${med.dosageLabel} • ${med.form.label} • ${med.scheduleSummary}',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          for (final t in med.scheduleTimes)
                                            Chip(
                                              label: Text(
                                                t.toFormattedString(),
                                                style: AppTheme.monoStyle(
                                                  context,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          if (med.mealRelation.key != 'none')
                                            Chip(
                                              label:
                                                  Text(med.mealRelation.label),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                          ],
                          if (scope == ShareScope.viewAdherence) ...[
                            const HudSectionHeader(title: 'Adherence Summary'),
                            const SizedBox(height: 10),
                            GlassHudCard(
                              accentColor: accent,
                              showCornerTicks: true,
                              child: Row(
                                children: [
                                  AdherenceRing(
                                    progress: adherenceRate,
                                    size: 86,
                                    strokeWidth: 8,
                                    progressColor: accent,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 14,
                                      runSpacing: 8,
                                      children: [
                                        Text(
                                          'Taken: $takenCount',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? AppTheme.statusTaken
                                                : AppTheme.statusTakenLight,
                                          ),
                                        ),
                                        Text(
                                          'Skipped: $skippedCount',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.statusSkipped,
                                          ),
                                        ),
                                        Text(
                                          'Total: $totalLogged',
                                          style: theme.textTheme.titleSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            HudSectionHeader(
                              title: 'Recent Dose Events',
                              counter:
                                  _doseLogs.length.toString().padLeft(2, '0'),
                            ),
                            const SizedBox(height: 10),
                            if (_doseLogs.isEmpty)
                              GlassHudCard(
                                child: Text(
                                  'No adherence logs available yet.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              for (final log in _doseLogs.take(25)) ...[
                                GlassHudCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    spacing: 8,
                                    children: [
                                      Text(
                                        log.status.label.toUpperCase(),
                                        style: AppTheme.hudLabelStyle(
                                          context,
                                          fontSize: 10,
                                          color: log.status == DoseStatus.taken
                                              ? (isDark
                                                  ? AppTheme.statusTaken
                                                  : AppTheme.statusTakenLight)
                                              : AppTheme.statusSkipped,
                                        ),
                                      ),
                                      Text(
                                        DateFormat('MMM d, HH:mm').format(
                                          log.scheduledDateTime.toLocal(),
                                        ),
                                        style: AppTheme.monoStyle(
                                          context,
                                          fontSize: 10.5,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ],
                          ],
                          if (scope == ShareScope.receiveMissedAlerts) ...[
                            HudSectionHeader(
                              title: 'Missed-Dose Alerts',
                              counter:
                                  missedLogs.length.toString().padLeft(2, '0'),
                            ),
                            const SizedBox(height: 10),
                            if (missedLogs.isEmpty)
                              GlassHudCard(
                                child: Text(
                                  'No missed doses reported.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              for (final log in missedLogs.take(20)) ...[
                                Builder(
                                  builder: (_) {
                                    final medName = widget
                                            .grant.includeMedNameInAlerts
                                        ? _medications
                                            .where(
                                              (m) => m.id == log.medicationId,
                                            )
                                            .firstOrNull
                                            ?.name
                                        : null;
                                    final message = NotificationService
                                        .buildCaregiverMissedAlertBody(
                                      includeMedicationName: widget
                                          .grant.includeMedNameInAlerts,
                                      medicationName: medName,
                                    );
                                    return GlassHudCard(
                                      accentColor: AppTheme.statusSkipped,
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.notifications_active_rounded,
                                            color: AppTheme.statusSkipped,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  message,
                                                  style: theme
                                                      .textTheme.bodyMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  DateFormat('MMM d, HH:mm')
                                                      .format(
                                                    log.scheduledDateTime
                                                        .toLocal(),
                                                  ),
                                                  style: AppTheme.monoStyle(
                                                    context,
                                                    fontSize: 10.5,
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                              ],
                          ],
                        ],
                      ),
          ),
        ),
      ),
    );
  }
}
