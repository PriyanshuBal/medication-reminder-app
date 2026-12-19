import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/medication.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/medication_icon.dart';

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
        const SliverAppBar(
          floating: true,
          title: Text('Medications'),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search medications...',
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
                        label: Text('All (${controller.medications.length})'),
                        selected: !_showLowStockOnly,
                        onSelected: (_) =>
                            setState(() => _showLowStockOnly = false),
                      ),
                      FilterChip(
                        avatar: const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: AppTheme.lowStockAmber,
                        ),
                        label: Text(
                          'Low Stock (${controller.lowStockMedications.length})',
                        ),
                        selected: _showLowStockOnly,
                        onSelected: (selected) =>
                            setState(() => _showLowStockOnly = selected),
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
                padding: const EdgeInsets.all(32),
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
                          ? 'Tap the button below to add your first prescription or supplement.'
                          : 'Try adjusting your search or filter.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            sliver: SliverList.separated(
              itemCount: meds.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final med = meds[index];
                return _MedicationListCard(
                  medication: med,
                  onEdit: () => widget.onEditMedication(med),
                  onToggleActive: () => controller.toggleMedicationActive(med.id),
                  onRefill: () => _showRefillDialog(context, controller, med),
                  onDelete: () => _confirmDelete(context, controller, med),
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
              Text('Current stock: ${med.stockCount}'),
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
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final amount = int.tryParse(textController.text.trim()) ?? 0;
                if (amount > 0) {
                  controller.refillStock(med.id, amount);
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('Add Stock'),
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
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusSkipped,
              ),
              onPressed: () {
                controller.deleteMedication(med.id);
                Navigator.of(ctx).pop();
              },
              child: const Text('Delete'),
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Opacity(
                    opacity: medication.isActive ? 1 : 0.45,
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
                          '${medication.dosageLabel} • ${medication.form.label}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _InfoTag(
                    icon: Icons.schedule_rounded,
                    label: timesLabel.isEmpty ? 'No times' : timesLabel,
                  ),
                  _InfoTag(
                    icon: Icons.calendar_today_rounded,
                    label: medication.scheduleSummary,
                  ),
                  _InfoTag(
                    icon: medication.isLowStock
                        ? Icons.warning_amber_rounded
                        : Icons.inventory_2_outlined,
                    label: '${medication.stockCount} left',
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
                    icon: const Icon(Icons.add_box_outlined, size: 17),
                    label: const Text('Refill'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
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
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: effectiveColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: effectiveColor,
            ),
          ),
        ],
      ),
    );
  }
}
