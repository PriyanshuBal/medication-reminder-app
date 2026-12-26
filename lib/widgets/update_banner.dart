import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/app_update_service.dart';
import '../services/telemetry_service.dart';
import 'hud_components.dart';

/// Clean, non-intrusive in-app update banner prompting users to download the
/// latest signed MedPulse APK directly when a newer release tag is published.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key, this.service});

  final AppUpdateService? service;

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  late final AppUpdateService _service;
  AppUpdateInfo? _update;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AppUpdateService();
    _check();
  }

  Future<void> _check() async {
    final info = await _service.checkForUpdate();
    if (!mounted || info == null) return;
    setState(() => _update = info);
    await TelemetryService.instance.logEvent('update_banner_shown');
  }

  Future<void> _download(AppUpdateInfo info) async {
    await TelemetryService.instance.logEvent('update_download_clicked');
    final uri = Uri.tryParse(info.downloadUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _update;
    if (info == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: GlassHudCard(
        accentColor: accent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.system_update_rounded, color: accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Update available (v${info.latestVersion})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Install the latest MedPulse release directly.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => _download(info),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('Update'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              onPressed: () async {
                await _service.dismissVersion(info.latestVersion);
                if (mounted) setState(() => _update = null);
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
