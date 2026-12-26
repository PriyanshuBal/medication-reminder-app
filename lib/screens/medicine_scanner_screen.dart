import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../services/medicine_database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import '../widgets/medication_icon.dart';

/// Fast, lightweight on-device OCR medicine label scanner (no QR/barcode mode).
class MedicineScannerScreen extends StatefulWidget {
  const MedicineScannerScreen({super.key});

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen> {
  final MedicineDatabaseService _dbService = MedicineDatabaseService();
  final ImagePicker _picker = ImagePicker();
  TextRecognizer? _textRecognizer;

  bool _isLookingUp = false;
  String? _statusMessage;
  String? _recognizedText;
  List<MedicineLookupResult> _ocrMatches = const [];

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    }
  }

  @override
  void dispose() {
    _textRecognizer?.close();
    super.dispose();
  }

  Future<void> _captureAndRecognize(ImageSource source) async {
    if (kIsWeb || _textRecognizer == null) {
      setState(() {
        _statusMessage =
            'On-device label scanning is supported on Android and iOS.';
      });
      return;
    }

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );
      if (picked == null) return;

      setState(() {
        _isLookingUp = true;
        _ocrMatches = const [];
        _recognizedText = null;
        _statusMessage = 'Reading medicine label...';
      });

      final inputImage = InputImage.fromFilePath(picked.path);
      final recognized = await _textRecognizer!.processImage(inputImage);
      final rawText = recognized.text.trim();

      if (rawText.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isLookingUp = false;
          _statusMessage =
              'No readable text detected. Try clearer lighting closer to the label.';
        });
        return;
      }

      final matches = await _dbService.matchOcrText(rawText);
      if (!mounted) return;
      setState(() {
        _recognizedText = rawText;
        _ocrMatches = matches;
        _isLookingUp = false;
        _statusMessage = matches.isEmpty
            ? 'Text captured. Tap a line below to fill the medication name.'
            : 'Found ${matches.length} match${matches.length == 1 ? '' : 'es'}. Tap one to auto-fill.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLookingUp = false;
          _statusMessage = 'Could not scan label: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final minTapTarget = minTapTargetForPlatform(context);
    final rawLines = (_recognizedText ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 2)
        .take(10)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Medicine Label'),
      ),
      body: HudGridBackground(
        child: SafeArea(
          top: false,
          child: AdaptiveContentContainer(
            maxWidth: AdaptiveBreakpoints.listMaxWidth,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                GlassHudCard(
                  accentColor: accent,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (_isLookingUp)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: accent,
                              ),
                            )
                          else
                            Icon(
                              Icons.document_scanner_outlined,
                              color: accent,
                              size: 20,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusMessage ??
                                  'Take a photo of the medicine strip or box to auto-fill details offline or online.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _isLookingUp
                                  ? null
                                  : () =>
                                      _captureAndRecognize(ImageSource.camera),
                              icon: const Icon(
                                Icons.camera_alt_rounded,
                                size: 18,
                              ),
                              label: const Text('Take Photo'),
                              style: FilledButton.styleFrom(
                                minimumSize: Size(0, minTapTarget),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isLookingUp
                                  ? null
                                  : () =>
                                      _captureAndRecognize(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_library_rounded,
                                size: 18,
                              ),
                              label: const Text('Gallery'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size(0, minTapTarget),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_ocrMatches.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const HudSectionHeader(title: 'Matches'),
                  const SizedBox(height: 10),
                  for (final item in _ocrMatches) ...[
                    GlassHudCard(
                      padding: const EdgeInsets.all(12),
                      accentColor: accent,
                      onTap: () => Navigator.of(context).pop(item),
                      child: Row(
                        children: [
                          MedicationIcon(
                            form: item.form,
                            color: accent,
                            size: 40,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.genericName.isNotEmpty
                                      ? item.genericName
                                      : item.displaySubtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.source,
                              style: AppTheme.hudLabelStyle(
                                context,
                                fontSize: 10,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                if (rawLines.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const HudSectionHeader(title: 'Detected Label Text'),
                  const SizedBox(height: 8),
                  Text(
                    'Tap a line to use it as the medication name:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final line in rawLines)
                        ActionChip(
                          label: Text(
                            line.length > 34
                                ? '${line.substring(0, 34)}…'
                                : line,
                          ),
                          onPressed: () {
                            final parsed = MedicineDatabaseService.parseStrength(
                              _recognizedText ?? line,
                            );
                            final form = MedicineDatabaseService.parseForm(
                              _recognizedText ?? line,
                            );
                            Navigator.of(context).pop(
                              MedicineLookupResult(
                                name: line,
                                dosage: parsed.dosage,
                                unit: parsed.unit,
                                form: form,
                                source: 'Label Scan',
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
