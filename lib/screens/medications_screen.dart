import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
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
  String? _selectedMedId;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final sizeClass = windowSizeClassOf(context);
    final isExpanded = sizeClass == WindowSizeClass.expanded;
    final hinge = AdaptiveBreakpoints.verticalHingeBoundsOf(context);
    final query = _searchQuery.trim().toLowerCase();

    final meds = controller.medications.where((med) {
      if (_showLowStockOnly && !med.isLowStock) return false;
      if (query.isEmpty) return true;
      return med.name.toLowerCase().contains(query) ||
          med.instructions.toLowerCase().contains(query) ||
          med.form.label.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final selectedMed = isExpanded && meds.isNotEmpty
        ? (meds.where((m) => m.id == _selectedMedId).firstOrNull ?? meds.first)
        : null;

    final listScroll = RefreshIndicator(
      color: theme.colorScheme.primary,
      onRefresh: () => controller.fullSync(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                          Flexible(
                            child: Text(
                              '${controller.activeMedications.length} Active',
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
                  child: Dismissible(
                    key: ValueKey('med_card_${med.id}'),
                    direction: DismissDirection.horizontal,
                    background: Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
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
                        widget.onEditMedication(med);
                      } else if (direction == DismissDirection.endToStart) {
                        _confirmDelete(context, controller, med);
                      }
                      return false;
                    },
                    child: _MedicationListCard(
                      medication: med,
                      isSelected: isExpanded && selectedMed?.id == med.id,
                      onTap: () {
                        if (isExpanded) {
                          setState(() => _selectedMedId = med.id);
                        } else {
                          widget.onEditMedication(med);
                        }
                      },
                      onEdit: () => widget.onEditMedication(med),
                      onToggleActive: () =>
                          controller.toggleMedicationActive(med.id),
                      onRefill: () =>
                          _showRefillDialog(context, controller, med),
                      onDelete: () => _confirmDelete(context, controller, med),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
      ),
    );

    if (!isExpanded || selectedMed == null) {
      return AdaptiveContentContainer(
        maxWidth: AdaptiveBreakpoints.listMaxWidth,
        child: listScroll,
      );
    }

    final hingeGap = hinge != null ? hinge.width + 16.0 : 16.0;
    return AdaptiveContentContainer(
      maxWidth: AdaptiveBreakpoints.dashboardMaxWidth,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 5, child: listScroll),
          SizedBox(width: hingeGap),
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 20, 16, 40),
              child: _MedicationDetailPane(
                medication: selectedMed,
                onEdit: () => widget.onEditMedication(selectedMed),
                onRefill: () =>
                    _showRefillDialog(context, controller, selectedMed),
                onDelete: () =>
                    _confirmDelete(context, controller, selectedMed),
                onToggleActive: () =>
                    controller.toggleMedicationActive(selectedMed.id),
              ),
            ),
          ),
        ],
      ),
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
    this.isSelected = false,
    this.onTap,
  });

  final Medication medication;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onRefill;
  final VoidCallback onDelete;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timesLabel = medication.scheduleTimes
        .map((t) => t.toFormattedString())
        .join(', ');

    return GlassHudCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      accentColor: isSelected
          ? theme.colorScheme.primary
          : medication.isActive
              ? medication.color
              : theme.colorScheme.onSurfaceVariant,
      showCornerTicks: isSelected,
      onTap: onTap ?? onEdit,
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
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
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

class _MedicationDetailPane extends StatelessWidget {
  const _MedicationDetailPane({
    required this.medication,
    required this.onEdit,
    required this.onRefill,
    required this.onDelete,
    required this.onToggleActive,
  });

  final Medication medication;
  final VoidCallback onEdit;
  final VoidCallback onRefill;
  final VoidCallback onDelete;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timesLabel = medication.scheduleTimes
        .map((t) => t.toFormattedString())
        .join(', ');

    return GlassHudCard(
      padding: const EdgeInsets.all(20),
      accentColor: medication.color,
      showCornerTicks: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MedicationIcon(
                form: medication.form,
                color: medication.color,
                size: 52,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medication.name,
                      softWrap: true,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${medication.dosageLabel} • ${medication.form.label}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: medication.isActive,
                onChanged: (_) => onToggleActive(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (medication.composition.isNotEmpty) ...[
            Text('COMPOSITION', style: AppTheme.hudLabelStyle(context)),
            const SizedBox(height: 4),
            Text(medication.composition, softWrap: true),
            const SizedBox(height: 12),
          ],
          Text('SCHEDULE', style: AppTheme.hudLabelStyle(context)),
          const SizedBox(height: 4),
          Text(
            '${medication.scheduleSummary} • ${timesLabel.isEmpty ? "No times" : timesLabel}',
            softWrap: true,
          ),
          const SizedBox(height: 12),
          Text('MEAL RELATION', style: AppTheme.hudLabelStyle(context)),
          const SizedBox(height: 4),
          Text(medication.mealRelation.label),
          const SizedBox(height: 12),
          Text('STOCK', style: AppTheme.hudLabelStyle(context)),
          const SizedBox(height: 4),
          Text(
            '${medication.stockCount} remaining (alert at ${medication.lowStockThreshold})',
          ),
          if (medication.instructions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('INSTRUCTIONS', style: AppTheme.hudLabelStyle(context)),
            const SizedBox(height: 4),
            Text(medication.instructions, softWrap: true),
          ],
          if (medication.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('NOTES', style: AppTheme.hudLabelStyle(context)),
            const SizedBox(height: 4),
            Text(medication.notes, softWrap: true),
          ],
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('EDIT'),
              ),
              OutlinedButton.icon(
                onPressed: onRefill,
                icon: const Icon(Icons.add_box_outlined, size: 18),
                label: const Text('REFILL'),
              ),
              TextButton.icon(
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppTheme.statusSkipped,
                ),
                label: const Text(
                  'DELETE',
                  style: TextStyle(color: AppTheme.statusSkipped),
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
          Flexible(
            child: Text(
              label,
              style: AppTheme.monoStyle(
                context,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: effectiveColor,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
