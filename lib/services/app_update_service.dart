import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.downloadUrl,
    this.releaseNotes = '',
  });

  final String latestVersion;
  final String downloadUrl;
  final String releaseNotes;
}

/// Checks GitHub Releases (public, zero secrets) for a newer signed APK
/// release so users get an in-app update prompt directly without hunting
/// for a new download link.
class AppUpdateService {
  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  static const String currentVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0',
  );
  static const int currentBuildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 1,
  );

  static const String _latestReleaseEndpoint =
      'https://api.github.com/repos/PriyanshuBal/medication-reminder-app/releases/latest';
  static const String _dismissedKey = 'dismissed_update_version_v1';

  final http.Client _client;

  /// Compares two semantic version strings (`X.Y.Z`, ignoring leading `v` or `+build`).
  /// Returns `true` if [latest] is strictly newer than [installed].
  static bool isNewerVersion(String latest, String installed) {
    List<int> parseParts(String raw) {
      final clean = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
      return clean
          .split('.')
          .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();
    }

    final a = parseParts(latest);
    final b = parseParts(installed);
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av > bv) return true;
      if (av < bv) return false;
    }
    return false;
  }

  Future<AppUpdateInfo?> checkForUpdate({bool ignoreDismissed = false}) async {
    try {
      final res = await _client
          .get(
            Uri.parse(_latestReleaseEndpoint),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (decoded['tag_name'] as String? ?? '').trim();
      if (tag.isEmpty) return null;

      final normalizedLatest = tag.replaceFirst(RegExp(r'^[vV]'), '');
      if (!isNewerVersion(normalizedLatest, currentVersion)) return null;

      if (!ignoreDismissed) {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getString(_dismissedKey) == normalizedLatest) {
          return null;
        }
      }

      final assets = decoded['assets'] as List<dynamic>? ?? const [];
      String? apkUrl;
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String? ?? '';
        if (name.endsWith('.apk') && url.startsWith('https://')) {
          apkUrl = url;
          break;
        }
      }

      final fallbackUrl = decoded['html_url'] as String? ?? '';
      final finalUrl = apkUrl ?? fallbackUrl;
      if (!finalUrl.startsWith('https://')) return null;

      return AppUpdateInfo(
        latestVersion: normalizedLatest,
        downloadUrl: finalUrl,
        releaseNotes: (decoded['body'] as String? ?? '').trim(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> dismissVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissedKey, version);
  }
}
