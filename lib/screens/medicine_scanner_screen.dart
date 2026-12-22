import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/medicine_database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import '../widgets/medication_icon.dart';

enum _ScanMode { barcode, textOcr }

class MedicineScannerScreen extends StatefulWidget {
  const MedicineScannerScreen({super.key});

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 180,
    cameraResolution: const Size(1920, 1080),
    autoZoom: true,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.dataMatrix,
    ],
  );
  final MedicineDatabaseService _dbService = MedicineDatabaseService();
  final TextEditingController _manualController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  TextRecognizer? _textRecognizer;

  late final AnimationController _scanLineController;
  _ScanMode _mode = _ScanMode.textOcr;
  bool _isLookingUp = false;
  bool _torchOn = false;
  String? _statusMessage;
  String? _lastScannedCode;
  String? _candidateCode;
  int _confirmCount = 0;
  String? _recognizedText;
  List<MedicineLookupResult> _ocrMatches = [];

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
    if (!kIsWeb) {
      _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    }
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    _scannerController.dispose();
    _manualController.dispose();
    _textRecognizer?.close();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_mode != _ScanMode.barcode || _isLookingUp) return;
    final code = capture.barcodes
        .map((b) => b.rawValue?.trim() ?? '')
        .firstWhere((v) => v.length >= 6, orElse: () => '');
    if (code.isEmpty || code == _lastScannedCode) return;

    // Require 2 consistent reads of the same code to eliminate misreads.
    if (code == _candidateCode) {
      _confirmCount++;
    } else {
      _candidateCode = code;
      _confirmCount = 1;
      setState(() {
        _statusMessage = 'Stabilizing lock on $code...';
      });
      return;
    }

    if (_confirmCount < 2) return;
    await HapticFeedback.mediumImpact();
    await _lookupCode(code);
  }

  Future<void> _lookupCode(String code) async {
    setState(() {
      _isLookingUp = true;
      _lastScannedCode = code;
      _statusMessage = 'Searching database for $code...';
    });

    try {
      final result = await _dbService.lookupByBarcode(code);
      if (!mounted) return;
      if (result != null) {
        Navigator.of(context).pop(result);
        return;
      }
      setState(() {
        _statusMessage =
            'Barcode $code not found. Switch to SCAN TEXT (OCR) to read the medicine strip directly.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Lookup failed. Check internet connection.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLookingUp = false);
      }
    }
  }

  Future<void> _captureAndRecognize(ImageSource source) async {
    if (kIsWeb || _textRecognizer == null) {
      setState(() {
        _statusMessage =
            'On-device OCR text scanning is supported on Android / iOS.';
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
        _ocrMatches = [];
        _recognizedText = null;
        _statusMessage = 'Reading medicine label with ML Kit OCR...';
      });

      final inputImage = InputImage.fromFilePath(picked.path);
      final recognized = await _textRecognizer!.processImage(inputImage);
      final rawText = recognized.text.trim();

      if (rawText.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isLookingUp = false;
          _statusMessage =
              'No readable text detected. Try clearer lighting closer to the strip.';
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
            ? 'Text captured — tap a line below to fill the name.'
            : 'Found ${matches.length} matching medicine${matches.length == 1 ? '' : 's'}! Tap one to auto-fill.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLookingUp = false;
          _statusMessage = 'OCR scan error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const accent = AppTheme.cyanAccent;

    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.darkBackground,
        foregroundColor: Colors.white,
        title: Text(
          _mode == _ScanMode.textOcr
              ? 'OCR // SCAN MEDICINE LABEL'
              : 'SCANNER // BARCODE & NDC',
          style: AppTheme.hudLabelStyle(
            context,
            fontSize: 11.5,
            color: accent,
            letterSpacing: 1.3,
          ),
        ),
        actions: _mode == _ScanMode.barcode
            ? [
                IconButton(
                  tooltip: 'Toggle torch',
                  onPressed: () async {
                    await _scannerController.toggleTorch();
                    setState(() => _torchOn = !_torchOn);
                  },
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _torchOn ? accent : Colors.white70,
                  ),
                ),
                IconButton(
                  tooltip: 'Switch camera',
                  onPressed: _scannerController.switchCamera,
                  icon: const Icon(
                    Icons.cameraswitch_rounded,
                    color: Colors.white70,
                  ),
                ),
              ]
            : null,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    avatar: const Icon(Icons.document_scanner_rounded, size: 16),
                    label: const Center(child: Text('SCAN TEXT (OCR)')),
                    selected: _mode == _ScanMode.textOcr,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _mode = _ScanMode.textOcr;
                      _statusMessage = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    avatar: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                    label: const Center(child: Text('BARCODE / NDC')),
                    selected: _mode == _ScanMode.barcode,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _mode = _ScanMode.barcode;
                      _statusMessage = null;
                    }),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _mode == _ScanMode.textOcr
                ? _buildOcrBody(context, accent)
                : _buildBarcodeBody(context, accent),
          ),
        ],
      ),
    );
  }

  Widget _buildOcrBody(BuildContext context, Color accent) {
    final theme = Theme.of(context);
    final rawLines = (_recognizedText ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 2)
        .take(10)
        .toList();

    return HudGridBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          GlassHudCard(
            accentColor: accent,
            showCornerTicks: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (_isLookingUp)
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.cyanAccent,
                        ),
                      )
                    else
                      BreathingGlowDot(color: accent, size: 7),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage ??
                            'Take a photo of the medicine strip or box — works offline for Indian & global brands.',
                        style: theme.textTheme.bodySmall,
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
                            : () => _captureAndRecognize(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('TAKE PHOTO'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLookingUp
                            ? null
                            : () => _captureAndRecognize(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_rounded, size: 18),
                        label: const Text('GALLERY'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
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
            const HudSectionHeader(title: 'Database Matches'),
            const SizedBox(height: 10),
            for (final item in _ocrMatches) ...[
              GlassHudCard(
                padding: const EdgeInsets.all(12),
                accentColor: accent,
                onTap: () => Navigator.of(context).pop(item),
                child: Row(
                  children: [
                    MedicationIcon(form: item.form, color: accent, size: 40),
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
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.source.toUpperCase(),
                        style: AppTheme.hudLabelStyle(
                          context,
                          fontSize: 8.5,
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
            const SizedBox(height: 14),
            const HudSectionHeader(title: 'Detected Label Lines'),
            const SizedBox(height: 8),
            Text(
              'Tap any detected line to use it as the medication name:',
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
                      line.length > 34 ? '${line.substring(0, 34)}…' : line,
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
                          source: 'OCR Text',
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBarcodeBody(BuildContext context, Color accent) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        const boxWidth = 276.0;
        const boxHeight = 160.0;
        final scanWindow = Rect.fromCenter(
          center: Offset(
            constraints.maxWidth / 2,
            (constraints.maxHeight - 130) / 2,
          ),
          width: boxWidth,
          height: boxHeight,
        );

        return Stack(
          children: [
            Positioned.fill(
              child: MobileScanner(
                controller: _scannerController,
                scanWindow: scanWindow,
                onDetect: _onDetect,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.9,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.58),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: scanWindow,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.9),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.3),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: AnimatedBuilder(
                  animation: _scanLineController,
                  builder: (context, _) {
                    final top = 12.0 + (_scanLineController.value * 132.0);
                    return Stack(
                      children: [
                        Positioned(
                          left: 10,
                          right: 10,
                          top: top,
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              color: accent,
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.8),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: SafeArea(
                top: false,
                child: GlassHudCard(
                  enableBlur: true,
                  accentColor: accent,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (_isLookingUp)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.cyanAccent,
                              ),
                            )
                          else
                            BreathingGlowDot(color: accent, size: 7),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusMessage ??
                                  'Hold steady — pharma barcode lock (EAN/UPC/DataMatrix).',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (_lastScannedCode != null && !_isLookingUp)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _lastScannedCode = null;
                                  _candidateCode = null;
                                  _confirmCount = 0;
                                  _statusMessage = null;
                                });
                              },
                              child: const Text('RESCAN'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _manualController,
                              style: AppTheme.monoStyle(
                                context,
                                fontSize: 12,
                                color: Colors.white,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Or type NDC / barcode...',
                                hintStyle: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                                fillColor: Colors.black.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _isLookingUp
                                ? null
                                : () {
                                    final code = _manualController.text.trim();
                                    if (code.isNotEmpty) {
                                      _lookupCode(code);
                                    }
                                  },
                            child: const Text('LOOKUP'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
