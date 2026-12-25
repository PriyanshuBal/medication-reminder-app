import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/medication.dart';
import '../models/schedule.dart';
import '../providers/medication_controller.dart';
import '../services/medicine_database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import '../widgets/medication_icon.dart';
import '../widgets/medicine_search_sheet.dart';
import 'medicine_scanner_screen.dart';

class MedicationFormScreen extends StatefulWidget {
  const MedicationFormScreen({super.key, this.existing});

  final Medication? existing;

  @override
  State<MedicationFormScreen> createState() => _MedicationFormScreenState();
}

class _MedicationFormScreenState extends State<MedicationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _compositionController;
  late final TextEditingController _dosageController;
  late final TextEditingController _unitController;
  late final TextEditingController _instructionsController;
  late final TextEditingController _stockController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _notesController;
  late final TextEditingController _intervalDaysController;

  late MedicationForm _form;
  late MealRelation _mealRelation;
  late RecurrenceType _recurrence;
  late DateTime _startDate;
  DateTime? _endDate;
  late int _colorValue;
  late List<DoseTime> _times;
  late List<int> _selectedDays;
  late bool _isActive;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final med = widget.existing;
    _nameController = TextEditingController(text: med?.name ?? '');
    _compositionController =
        TextEditingController(text: med?.composition ?? '');
    _dosageController = TextEditingController(text: med?.dosage ?? '1');
    _unitController = TextEditingController(text: med?.unit ?? 'mg');
    _instructionsController =
        TextEditingController(text: med?.instructions ?? '');
    _stockController =
        TextEditingController(text: (med?.stockCount ?? 30).toString());
    _thresholdController =
        TextEditingController(text: (med?.lowStockThreshold ?? 7).toString());
    _notesController = TextEditingController(text: med?.notes ?? '');
    _intervalDaysController =
        TextEditingController(text: (med?.intervalDays ?? 2).toString());

    _form = med?.form ?? MedicationForm.tablet;
    _mealRelation = med?.mealRelation ?? MealRelation.none;
    _recurrence = med?.recurrence ?? RecurrenceType.daily;
    _startDate = med?.startDate ?? DateTime.now();
    _endDate = med?.endDate;
    _colorValue =
        med?.colorValue ?? AppTheme.medicationPalette.first.toARGB32();
    _times = med != null
        ? [...med.scheduleTimes]
        : [const DoseTime(hour: 9, minute: 0)];
    _selectedDays = med != null ? [...med.daysOfWeek] : [];
    _isActive = med?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _compositionController.dispose();
    _dosageController.dispose();
    _unitController.dispose();
    _instructionsController.dispose();
    _stockController.dispose();
    _thresholdController.dispose();
    _notesController.dispose();
    _intervalDaysController.dispose();
    super.dispose();
  }

  void _applyLookupResult(MedicineLookupResult result) {
    setState(() {
      _nameController.text = result.name;
      if (result.genericName.isNotEmpty) {
        _compositionController.text = result.genericName;
      }
      if (result.dosage.isNotEmpty) {
        _dosageController.text = result.dosage;
        _unitController.text = result.unit;
      }
      _form = result.form;
      if (result.instructions.isNotEmpty &&
          _instructionsController.text.trim().isEmpty) {
        _instructionsController.text = result.instructions;
      }
      final noteParts = <String>[];
      if (result.genericName.isNotEmpty &&
          result.genericName.toLowerCase() != result.name.toLowerCase()) {
        noteParts.add('Generic: ${result.genericName}');
      }
      if (result.manufacturer.isNotEmpty) {
        noteParts.add('Mfr: ${result.manufacturer}');
      }
      if (result.barcode.isNotEmpty) {
        noteParts.add('Barcode: ${result.barcode}');
      }
      if (noteParts.isNotEmpty) {
        _notesController.text = noteParts.join(' • ');
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Auto-filled "${result.name}" from ${result.source}.'),
      ),
    );
  }

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push<MedicineLookupResult>(
      MaterialPageRoute(builder: (_) => const MedicineScannerScreen()),
    );
    if (result != null && mounted) {
      _applyLookupResult(result);
    }
  }

  Future<void> _openDatabaseSearch() async {
    final result = await MedicineSearchSheet.show(context);
    if (result != null && mounted) {
      _applyLookupResult(result);
    }
  }

  Future<void> _addReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
    );
    if (picked == null) return;
    final doseTime = DoseTime.fromTimeOfDay(picked);
    if (_times.contains(doseTime)) return;
    setState(() {
      _times = [..._times, doseTime]
        ..sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes));
    });
  }

  Future<void> _editReminderTime(DoseTime existing) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: existing.toTimeOfDay(),
    );
    if (picked == null) return;
    final updated = DoseTime.fromTimeOfDay(picked);
    if (updated == existing) return;
    setState(() {
      final next = [..._times]..remove(existing);
      if (!next.contains(updated)) {
        next.add(updated);
      }
      next.sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes));
      _times = next;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one reminder time.')),
      );
      return;
    }

    if (_endDate != null) {
      final startOnly =
          DateTime(_startDate.year, _startDate.month, _startDate.day);
      final endOnly = DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
      if (!endOnly.isAfter(startOnly)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('End date must be after start date.')),
        );
        return;
      }
    }
    if (_recurrence == RecurrenceType.weekly && _selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one weekday for a weekly schedule.'),
        ),
      );
      return;
    }

    final intervalDays = int.tryParse(_intervalDaysController.text.trim()) ?? 2;
    final controller = context.read<MedicationController>();
    final med = Medication(
      id: widget.existing?.id ?? '',
      name: _nameController.text.trim(),
      composition: _compositionController.text.trim(),
      dosage: _dosageController.text.trim(),
      unit: _unitController.text.trim(),
      form: _form,
      instructions: _instructionsController.text.trim(),
      colorValue: _colorValue,
      stockCount: int.tryParse(_stockController.text.trim()) ?? 0,
      lowStockThreshold: int.tryParse(_thresholdController.text.trim()) ?? 7,
      scheduleTimes: _times,
      daysOfWeek: _recurrence == RecurrenceType.weekly
          ? ([..._selectedDays]..sort())
          : const [],
      isActive: _isActive,
      notes: _notesController.text.trim(),
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      mealRelation: _mealRelation,
      recurrence: _recurrence,
      intervalDays: intervalDays < 2 ? 2 : intervalDays,
      startDate: _startDate,
      endDate: _endDate,
    );

    if (_isEditing) {
      await controller.updateMedication(med);
    } else {
      await controller.addMedication(med);
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedColor = Color(_colorValue);
    final isExpanded = windowSizeClassOf(context) == WindowSizeClass.expanded;
    final minTapTarget = minTapTargetForPlatform(context);
    const dayLabels = {
      1: 'M',
      2: 'T',
      3: 'W',
      4: 'T',
      5: 'F',
      6: 'S',
      7: 'S',
    };

    final dosageField = TextFormField(
      controller: _dosageController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Dosage',
        hintText: '500',
      ),
      onChanged: (_) => setState(() {}),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Required' : null,
    );
    final unitField = TextFormField(
      controller: _unitController,
      decoration: const InputDecoration(
        labelText: 'Unit',
        hintText: 'mg',
      ),
      onChanged: (_) => setState(() {}),
    );

    final startDateButton = OutlinedButton.icon(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _startDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _startDate = picked);
        }
      },
      icon: const Icon(Icons.event_rounded, size: 17),
      label: Text(
        'START ${_startDate.year}-${_startDate.month.toString().padLeft(2, '0')}-${_startDate.day.toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 11),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, minTapTarget),
      ),
    );
    final endDateButton = OutlinedButton.icon(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _endDate ?? _startDate.add(const Duration(days: 30)),
          firstDate: _startDate.add(const Duration(days: 1)),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _endDate = picked);
        }
      },
      icon: const Icon(Icons.event_busy_rounded, size: 17),
      label: Text(
        _endDate == null
            ? 'END (OPTIONAL)'
            : '${_endDate!.year}-${_endDate!.month.toString().padLeft(2, '0')}-${_endDate!.day.toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 11),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, minTapTarget),
      ),
    );

    final stockField = TextFormField(
      controller: _stockController,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Current stock',
      ),
    );
    final thresholdField = TextFormField(
      controller: _thresholdController,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Low stock alert at',
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Medication' : 'Add Medication'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AdaptiveFocusHover(
              borderRadius: 20,
              child: FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: Size(minTapTarget, minTapTarget),
                ),
                child: const Text('SAVE'),
              ),
            ),
          ),
        ],
      ),
      body: HudGridBackground(
        child: SafeArea(
          top: false,
          child: AdaptiveContentContainer(
            maxWidth: AdaptiveBreakpoints.formMaxWidth,
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AdaptiveFocusHover(
                          borderRadius: 12,
                          child: FilledButton.icon(
                            onPressed: _openScanner,
                            icon: const Icon(
                              Icons.document_scanner_rounded,
                              size: 18,
                            ),
                            label: const Text('SCAN / OCR'),
                            style: FilledButton.styleFrom(
                              minimumSize: Size(0, minTapTarget),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AdaptiveFocusHover(
                          borderRadius: 12,
                          child: OutlinedButton.icon(
                            onPressed: _openDatabaseSearch,
                            icon: const Icon(
                              Icons.manage_search_rounded,
                              size: 18,
                            ),
                            label: const Text('SEARCH DB'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size(0, minTapTarget),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GlassHudCard(
                    accentColor: selectedColor,
                    showCornerTicks: true,
                    child: Row(
                      children: [
                        MedicationIcon(
                          form: _form,
                          color: selectedColor,
                          size: 52,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PREVIEW // ${_form.label.toUpperCase()}',
                                style: AppTheme.hudLabelStyle(
                                  context,
                                  fontSize: 9.2,
                                  color: selectedColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _nameController.text.trim().isEmpty
                                    ? 'Medication Name'
                                    : _nameController.text.trim(),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_dosageController.text.trim()} ${_unitController.text.trim()}  •  ${_times.length} reminder${_times.length == 1 ? '' : 's'}/day',
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Medication name',
                      hintText: 'e.g., Metformin, Vitamin D3',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter a medication name'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _compositionController,
                    decoration: const InputDecoration(
                      labelText: 'Composition (optional)',
                      hintText:
                          'e.g., Telmisartan 40 mg + Chlorthalidone 12.5 mg',
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (isExpanded)
                    Row(
                      children: [
                        Expanded(flex: 2, child: dosageField),
                        const SizedBox(width: 12),
                        Expanded(child: unitField),
                      ],
                    )
                  else ...[
                    dosageField,
                    const SizedBox(height: 14),
                    unitField,
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'FORM',
                    style: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in MedicationForm.values)
                        ChoiceChip(
                          avatar: Icon(
                            MedicationIcon.iconForForm(f),
                            size: 16,
                          ),
                          label: Text(f.label),
                          selected: _form == f,
                          onSelected: (_) => setState(() => _form = f),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'ACCENT COLOR',
                    style: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final color in AppTheme.medicationPalette)
                        AdaptiveFocusHover(
                          borderRadius: 24,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () =>
                                setState(() => _colorValue = color.toARGB32()),
                            child: SizedBox(
                              width: minTapTarget,
                              height: minTapTarget,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _colorValue == color.toARGB32()
                                          ? theme.colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                    boxShadow: _colorValue == color.toARGB32()
                                        ? [
                                            BoxShadow(
                                              color: color.withValues(
                                                alpha: 0.45,
                                              ),
                                              blurRadius: 10,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: _colorValue == color.toARGB32()
                                      ? const Icon(
                                          Icons.check_rounded,
                                          color: Color(0xFF041318),
                                          size: 18,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'REMINDER TIMES',
                          style: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                        ),
                      ),
                      AdaptiveFocusHover(
                        borderRadius: 12,
                        child: TextButton.icon(
                          onPressed: _addReminderTime,
                          icon: const Icon(Icons.add_alarm_rounded, size: 17),
                          label: const Text('ADD TIME'),
                          style: TextButton.styleFrom(
                            minimumSize: Size(minTapTarget, minTapTarget),
                            textStyle: AppTheme.hudLabelStyle(
                              context,
                              fontSize: 10.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final time in _times)
                        InputChip(
                          isEnabled: true,
                          avatar: Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          label: Text(
                            time.toFormattedString(),
                            style: AppTheme.monoStyle(
                              context,
                              fontSize: 12,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          onPressed: () => _editReminderTime(time),
                          onDeleted: _times.length > 1
                              ? () => setState(() => _times.remove(time))
                              : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'MEAL RELATION',
                    style: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final meal in MealRelation.values)
                        ChoiceChip(
                          label: Text(meal.label),
                          selected: _mealRelation == meal,
                          onSelected: (_) =>
                              setState(() => _mealRelation = meal),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'RECURRENCE',
                    style: AppTheme.hudLabelStyle(context, fontSize: 10.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in RecurrenceType.values)
                        ChoiceChip(
                          label: Text(r.label),
                          selected: _recurrence == r,
                          onSelected: (_) => setState(() {
                            _recurrence = r;
                            if (r == RecurrenceType.weekly &&
                                _selectedDays.isEmpty) {
                              _selectedDays = [DateTime.now().weekday];
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_recurrence == RecurrenceType.everyNDays) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _intervalDaysController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Repeat every N days (min 2)',
                        hintText: 'e.g., 2 for alternate days',
                      ),
                    ),
                  ],
                  if (_recurrence == RecurrenceType.weekly) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in dayLabels.entries)
                          ChoiceChip(
                            label: Text(
                              entry.value,
                              style: AppTheme.monoStyle(context, fontSize: 11),
                            ),
                            showCheckmark: false,
                            selected: _selectedDays.contains(entry.key),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  if (!_selectedDays.contains(entry.key)) {
                                    _selectedDays.add(entry.key);
                                  }
                                } else if (_selectedDays.length > 1) {
                                  _selectedDays.remove(entry.key);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (isExpanded)
                    Row(
                      children: [
                        Expanded(
                          child: AdaptiveFocusHover(
                            borderRadius: 12,
                            child: startDateButton,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AdaptiveFocusHover(
                            borderRadius: 12,
                            child: endDateButton,
                          ),
                        ),
                        if (_endDate != null)
                          IconButton(
                            tooltip: 'Clear end date',
                            constraints: BoxConstraints(
                              minWidth: minTapTarget,
                              minHeight: minTapTarget,
                            ),
                            onPressed: () => setState(() => _endDate = null),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdaptiveFocusHover(
                          borderRadius: 12,
                          child: startDateButton,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: AdaptiveFocusHover(
                                borderRadius: 12,
                                child: endDateButton,
                              ),
                            ),
                            if (_endDate != null)
                              IconButton(
                                tooltip: 'Clear end date',
                                constraints: BoxConstraints(
                                  minWidth: minTapTarget,
                                  minHeight: minTapTarget,
                                ),
                                onPressed: () =>
                                    setState(() => _endDate = null),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                          ],
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _instructionsController,
                    decoration: const InputDecoration(
                      labelText: 'Instructions',
                      hintText: 'e.g., Take with food, Before bedtime',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _compositionController,
                    decoration: const InputDecoration(
                      labelText: 'Composition (optional)',
                      hintText:
                          'e.g., Telmisartan 40 mg + Chlorthalidone 12.5 mg',
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (isExpanded)
                    Row(
                      children: [
                        Expanded(child: stockField),
                        const SizedBox(width: 12),
                        Expanded(child: thresholdField),
                      ],
                    )
                  else ...[
                    stockField,
                    const SizedBox(height: 14),
                    thresholdField,
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    maxLength: 280,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional, max 280 chars)',
                      hintText: 'Doctor instructions, refill notes, etc.',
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
