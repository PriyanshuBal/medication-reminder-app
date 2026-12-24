import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/medication.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/data_backup_sheet.dart';
import '../widgets/export_schedule_sheet.dart';
import '../widgets/hud_components.dart';
import '../widgets/medication_icon.dart';
import 'sharing_screen.dart';

class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({
    super.key,
    required this.onAddMedication,
    required this.onEditMedication,
  });

  final VoidCallback onAddMedication;
  final ValueChanged<Medication> onEditMedication;

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  String _searchQuery = '';
  bool _showLowStockOnly = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final query = _searchQuery.trim().toLowerCase();

    final meds = controller.medications.where((med) {
      if (_showLowStockOnly && !med.isLowStock) return false;
      if (query.isEmpty) return true;
      return med.name.toLowerCase().contains(query) ||
          med.instructions.toLowerCase().contains(query) ||
          med.form.label.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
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
                          Text(
                            'INVENTORY // ${controller.activeMedications.length} ACTIVE',
                            style: AppTheme.hudLabelStyle(
                              context,
                              fontSize: 10,
                              color: theme.colorScheme.primary,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Medications',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add medication',
                  onPressed: widget.onAddMedication,
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.16 : 0.12,
                    ),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Caregiver & family sharing',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SharingScreen(),
                    ),
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.12 : 0.08,
                    ),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    Icons.group_outlined,
                    size: 19,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Data, backup & sync',
                  onPressed: () => DataBackupSheet.show(context),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.12 : 0.08,
                    ),
                    side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    Icons.shield_outlined,
                    size: 19,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search inventory...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: Text(
                          'ALL (${controller.medications.length})',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 10.5,
                            color: !_showLowStockOnly
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        selected: !_showLowStockOnly,
                        onSelected: (_) =>
                            setState(() => _showLowStockOnly = false),
                      ),
                      FilterChip(
                        avatar: const Icon(
                          Icons.warning_amber_rounded,
                          size: 15,
                          color: AppTheme.lowStockAmber,
                        ),
                        label: Text(
                          'LOW STOCK (${controller.lowStockMedications.length})',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 10.5,
                            color: _showLowStockOnly
                                ? AppTheme.lowStockAmber
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        selected: _showLowStockOnly,
                        onSelected: (selected) =>
                            setState(() => _showLowStockOnly = selected),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 15,
                          color: theme.colorScheme.primary,
                        ),
                        label: Text(
                          'Export schedule (PDF)',
                          style: AppTheme.hudLabelStyle(
                            context,
                            fontSize: 10.2,
                            color: theme.colorScheme.primary,
                            letterSpacing: 0.6,
                          ),
                        ),
                        onPressed: () => ExportScheduleSheet.show(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (meds.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 32, 32, 120),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 54,
                      color: theme.colorScheme.primary.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      controller.medications.isEmpty
                          ? 'No medications yet'
                          : 'No matching medications',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      controller.medications.isEmpty
                          ? 'Tap ADD MED to register your first prescription or supplement.'
                          : 'Try adjusting your search or filter.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (controller.medications.isEmpty) ...[
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: widget.onAddMedication,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('ADD MEDICATION'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            sliver: SliverList.separated(
              itemCount: meds.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final med = meds[index];
                return AnimatedHudEntrance(
                  delayMs: index * 50,
                  child: _MedicationListCard(
                    medication: med,
                    onEdit: () => widget.onEditMedication(med),
                    onToggleActive: () =>
                        controller.toggleMedicationActive(med.id),
                    onRefill: () =>
                        _showRefillDialog(context, controller, med),
                    onDelete: () => _confirmDelete(context, controller, med),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _showRefillDialog(
    BuildContext context,
    MedicationController controller,
    Medication med,
  ) {
    final textController = TextEditingController(text: '30');
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Refill ${med.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CURRENT STOCK: ${med.stockCount}',
                style: AppTheme.hudLabelStyle(ctx, fontSize: 10.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Units to add',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () {
                final amount = int.tryParse(textController.text.trim()) ?? 0;
                if (amount > 0) {
                  controller.refillStock(med.id, amount);
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('ADD STOCK'),
            ),
          ],
        );
      },
    );
  }

  void _confirmDelete(
    BuildContext context,
    MedicationController controller,
    Medication med,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Delete medication?'),
          content: Text(
            'This will remove ${med.name}, its reminders, and its logged history.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusSkipped,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                controller.deleteMedication(med.id);
                Navigator.of(ctx).pop();
              },
              child: const Text('DELETE'),
            ),
          ],
        );
      },
    );
  }
}

class _MedicationListCard extends StatelessWidget {
  const _MedicationListCard({
    required this.medication,
    required this.onEdit,
    required this.onToggleActive,
    required this.onRefill,
    required this.onDelete,
  });

  final Medication medication;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onRefill;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timesLabel = medication.scheduleTimes
        .map((t) => t.toFormattedString())
        .join(', ');

    return GlassHudCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      accentColor: medication.isActive
          ? medication.color
          : theme.colorScheme.onSurfaceVariant,
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Opacity(
                opacity: medication.isActive ? 1 : 0.4,
                child: MedicationIcon(
                  form: medication.form,
                  color: medication.color,
                  size: 46,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medication.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: medication.isActive
                            ? null
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${medication.dosageLabel}  •  ${medication.form.label}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: medication.isActive,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => onToggleActive(),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _InfoTag(
                icon: Icons.schedule_rounded,
                label: timesLabel.isEmpty ? 'NO TIMES' : timesLabel,
              ),
              _InfoTag(
                icon: Icons.calendar_today_rounded,
                label: medication.scheduleSummary.toUpperCase(),
              ),
              _InfoTag(
                icon: medication.isLowStock
                    ? Icons.warning_amber_rounded
                    : Icons.inventory_2_outlined,
                label: '${medication.stockCount} LEFT',
                color: medication.isLowStock ? AppTheme.lowStockAmber : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onRefill,
                icon: const Icon(Icons.add_box_outlined, size: 16),
                label: const Text('REFILL'),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: AppTheme.hudLabelStyle(context, fontSize: 10.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('EDIT'),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: AppTheme.hudLabelStyle(context, fontSize: 10.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppTheme.statusSkipped,
                ),
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveColor = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.24),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: effectiveColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTheme.monoStyle(
              context,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: effectiveColor,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
