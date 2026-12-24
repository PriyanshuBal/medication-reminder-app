import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../providers/medication_controller.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'hud_components.dart';

/// Futuristic HUD modal for inspecting stored records, exporting/importing
/// versioned JSON backups, rolling back to the local safety snapshot, and
/// displaying Firebase cloud sync status.
class DataBackupSheet extends StatefulWidget {
  const DataBackupSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAdaptiveModal<void>(
      context: context,
      builder: (_) => const DataBackupSheet(),
    );
  }

  @override
  State<DataBackupSheet> createState() => _DataBackupSheetState();
}

class _DataBackupSheetState extends State<DataBackupSheet> {
  StorageInspection? _inspection;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadInspection();
  }

  Future<void> _loadInspection() async {
    final controller = context.read<MedicationController>();
    final info = await controller.inspectStorage();
    if (mounted) {
      setState(() => _inspection = info);
    }
  }

  Future<void> _copyBackup() async {
    setState(() => _busy = true);
    try {
      final controller = context.read<MedicationController>();
      final json = await controller.exportBackup();
      await Clipboard.setData(ClipboardData(text: json));
      if (!mounted) return;
      _showMessage('Backup JSON copied to clipboard.');
    } catch (e) {
      if (mounted) _showMessage('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openImportDialog() async {
    final textController = TextEditingController();
    var mergeMode = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Import JSON Backup'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A local safety snapshot is captured automatically before importing.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: textController,
                      maxLines: 6,
                      style: AppTheme.monoStyle(ctx, fontSize: 11),
                      decoration: const InputDecoration(
                        hintText: 'Paste exported backup JSON here...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: mergeMode,
                      onChanged: (v) =>
                          setDialogState(() => mergeMode = v ?? true),
                      title: const Text('Merge with existing records'),
                      subtitle: const Text('Uncheck to replace all local data'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('CANCEL'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('IMPORT'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;
    final raw = textController.text.trim();
    if (raw.isEmpty) {
      _showMessage('Paste valid backup JSON first.');
      return;
    }

    setState(() => _busy = true);
    try {
      final controller = context.read<MedicationController>();
      await controller.importBackup(raw, merge: mergeMode);
      await _loadInspection();
      if (!mounted) return;
      _showMessage(
        mergeMode
            ? 'Backup merged safely (safety snapshot saved).'
            : 'Backup restored (safety snapshot saved).',
      );
    } catch (e) {
      if (mounted) _showMessage('Invalid backup: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreSafetySnapshot() async {
    setState(() => _busy = true);
    try {
      final controller = context.read<MedicationController>();
      final ok = await controller.restoreFromSafetyBackup();
      await _loadInspection();
      if (!mounted) return;
      _showMessage(
        ok
            ? 'Restored previous safety snapshot.'
            : 'No safety snapshot available yet.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inspection = _inspection;
    final accent = theme.colorScheme.primary;
    final syncColor = controller.isCloudConfigured
        ? (isDark ? AppTheme.statusTaken : AppTheme.statusTakenLight)
        : AppTheme.statusSnoozed;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BreathingGlowDot(color: accent, size: 7),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'DATA, BACKUP & SYNC',
                        style: AppTheme.hudLabelStyle(
                          context,
                          fontSize: 12,
                          color: accent,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: syncColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: syncColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    controller.syncState.label,
                    style: AppTheme.hudLabelStyle(
                      context,
                      fontSize: 9.2,
                      color: syncColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GlassHudCard(
              padding: const EdgeInsets.all(14),
              accentColor: accent,
              child: inspection == null
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STORAGE INSPECTION // SCHEMA V${inspection.schemaVersion}',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 9.5,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _CountTile(
                              label: 'MEDICATIONS',
                              value: inspection.medicationCount.toString(),
                              color: accent,
                            ),
                            _CountTile(
                              label: 'DOSE LOGS',
                              value: inspection.doseLogCount.toString(),
                              color: isDark
                                  ? AppTheme.neonBlue
                                  : AppTheme.lightBlue,
                            ),
                            _CountTile(
                              label: 'SNAPSHOT',
                              value:
                                  inspection.hasSafetyBackup ? 'READY' : 'NONE',
                              color: inspection.hasSafetyBackup
                                  ? (isDark
                                      ? AppTheme.statusTaken
                                      : AppTheme.statusTakenLight)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        if (inspection.lastBackupAt != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'LAST SNAPSHOT: ${DateFormat('MMM d, HH:mm').format(inspection.lastBackupAt!.toLocal())}',
                            style: AppTheme.monoStyle(
                              context,
                              fontSize: 10.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            GlassHudCard(
              padding: const EdgeInsets.all(13),
              accentColor: syncColor,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    controller.isCloudConfigured
                        ? Icons.cloud_done_rounded
                        : Icons.cloud_off_rounded,
                    color: syncColor,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      controller.isCloudConfigured
                          ? 'Firebase Auth & offline-first Firestore sync are active for your account.'
                          : 'Cloud sync is ready to connect. Add google-services.json + firebase_options.dart (see docs/FIREBASE_SETUP.md) to enable anonymous start and Email/Password linking.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _copyBackup,
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('EXPORT JSON'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _openImportDialog,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('IMPORT JSON'),
                  ),
                ),
              ],
            ),
            if (inspection?.hasSafetyBackup ?? false) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _busy ? null : _restoreSafetySnapshot,
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('ROLLBACK TO SAFETY SNAPSHOT'),
                  style: TextButton.styleFrom(
                    textStyle: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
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
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTheme.hudLabelStyle(
            context,
            fontSize: 8.8,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}
