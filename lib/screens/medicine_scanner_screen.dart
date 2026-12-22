import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/medicine_database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';

class MedicineScannerScreen extends StatefulWidget {
  const MedicineScannerScreen({super.key});

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final MedicineDatabaseService _dbService = MedicineDatabaseService();
  final TextEditingController _manualController = TextEditingController();

  late final AnimationController _scanLineController;
  bool _isLookingUp = false;
  bool _torchOn = false;
  String? _statusMessage;
  String? _lastScannedCode;

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isLookingUp) return;
    final code = capture.barcodes
        .map((b) => b.rawValue?.trim() ?? '')
        .firstWhere((v) => v.isNotEmpty, orElse: () => '');
    if (code.isEmpty || code == _lastScannedCode) return;

    await _lookupCode(code);
  }

  Future<void> _lookupCode(String code) async {
    setState(() {
      _isLookingUp = true;
      _lastScannedCode = code;
      _statusMessage = 'Querying OpenFDA for $code...';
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
            'Barcode $code not found in OpenFDA / OpenFoodFacts. Try searching by name.';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const accent = AppTheme.cyanAccent;

    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.darkBackground,
        foregroundColor: Colors.white,
        title: Text(
          'SCANNER // NDC / BARCODE',
          style: AppTheme.hudLabelStyle(
            context,
            fontSize: 12,
            color: accent,
            letterSpacing: 1.4,
          ),
        ),
        actions: [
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
            icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white70),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
            ),
          ),
          // Subtle darkened vignette framing the cyan HUD reticle.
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
          // Center scanning reticle with animated cyan line.
          Center(
            child: Container(
              width: 260,
              height: 170,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accent.withValues(alpha: 0.85),
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: AnimatedBuilder(
                animation: _scanLineController,
                builder: (context, _) {
                  final top = 12.0 + (_scanLineController.value * 140.0);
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
                                color: accent.withValues(alpha: 0.75),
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
          // Bottom HUD status & manual NDC/barcode fallback.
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
                              color: accent,
                            ),
                          )
                        else
                          const BreathingGlowDot(color: accent, size: 7),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage ??
                                'Align medicine box barcode / NDC inside the frame.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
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
      ),
    );
  }
}
