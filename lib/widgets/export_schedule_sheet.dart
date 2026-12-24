import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../providers/medication_controller.dart';
import '../services/pdf_export_service.dart';
import '../theme/app_theme.dart';
import 'hud_components.dart';

class ExportScheduleSheet extends StatefulWidget {
  const ExportScheduleSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAdaptiveModal<void>(
      context: context,
      builder: (_) => const ExportScheduleSheet(),
    );
  }

  @override
  State<ExportScheduleSheet> createState() => _ExportScheduleSheetState();
}

class _ExportScheduleSheetState extends State<ExportScheduleSheet> {
  final _nameController = TextEditingController();
  ExportRange _selectedRange = ExportRange.last30Days;
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _exportPdf() async {
    setState(() => _busy = true);
    try {
      final controller = context.read<MedicationController>();
      final now = DateTime.now();
      final bytes = await controller.generateSchedulePdf(
        range: _selectedRange,
        patientDisplayName: _nameController.text.trim(),
        generatedAt: now,
      );
      final fileName = PdfExportService.buildFileName(now);

      await Printing.sharePdf(bytes: bytes, filename: fileName);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported $fileName on-device.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final minTapTarget = minTapTargetForPlatform(context);

    final optionsColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BreathingGlowDot(color: accent, size: 7),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'EXPORT SCHEDULE (PDF)',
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
        const SizedBox(height: 8),
        Text(
          'Generated 100% on-device for doctor visits. Nothing is uploaded to a third-party server.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'EXPORT RANGE',
          style: AppTheme.hudLabelStyle(context, fontSize: 10),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final range in ExportRange.values)
              ChoiceChip(
                label: Text(range.label),
                selected: _selectedRange == range,
                onSelected: (_) => setState(() => _selectedRange = range),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Patient display name (optional)',
            hintText: 'Appears on the PDF header only',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: AdaptiveFocusHover(
            borderRadius: 12,
            child: FilledButton.icon(
              onPressed: _busy ? null : _exportPdf,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('EXPORT SCHEDULE (PDF)'),
              style: FilledButton.styleFrom(
                minimumSize: Size(0, minTapTarget),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ),
      ],
    );

    final previewCard = GlassHudCard(
      accentColor: accent,
      showCornerTicks: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PDF DOCUMENT PREVIEW',
            style: AppTheme.hudLabelStyle(
              context,
              fontSize: 10,
              color: accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Format: A4 / Letter (On-device)',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Range: ${_selectedRange.label}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Includes: Medication table, dose times, meal flags, recurrence & adherence summary.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide =
              constraints.maxWidth >= AdaptiveBreakpoints.mediumMinWidth;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: optionsColumn),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: previewCard),
                    ],
                  )
                : optionsColumn,
          );
        },
      ),
    );
  }
}
