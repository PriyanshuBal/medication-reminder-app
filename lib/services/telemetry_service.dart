import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Strict privacy-safe telemetry wrapper for Firebase Analytics, Crashlytics,
/// and App Check.
///
/// PRIVACY RULE: Never log medication names, dosages, compositions, times,
/// emails, phone numbers, or personal health data. Only allowlisted event names
/// and non-PII parameters (such as partner code) are emitted.
class TelemetryService {
  TelemetryService._();
  static final TelemetryService instance = TelemetryService._();

  bool _enabled = false;
  FirebaseAnalytics? _analytics;

  static const bool _useAppCheckDebug = bool.fromEnvironment(
    'APP_CHECK_DEBUG',
    defaultValue: kDebugMode,
  );

  static const Set<String> allowedEvents = {
    'app_opened',
    'onboarding_auth_shown',
    'onboarding_guest_chosen',
    'auth_signed_in',
    'medication_added',
    'dose_logged',
    'pdf_exported',
    'caregiver_invite_created',
    'caregiver_invite_accepted',
    'update_banner_shown',
    'update_download_clicked',
    'partner_code_attributed',
  };

  /// Activates App Check (Play Integrity in release, Debug provider in CI/dev),
  /// Crashlytics error handlers, and Analytics after Firebase initialization.
  Future<void> initialize({required bool firebaseConfigured}) async {
    if (!firebaseConfigured || kIsWeb) return;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: _useAppCheckDebug
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
      );
    } catch (e) {
      debugPrint('App Check activation skipped: $e');
    }

    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      debugPrint('Crashlytics setup skipped: $e');
    }

    try {
      _analytics = FirebaseAnalytics.instance;
      _enabled = true;
      await logEvent('app_opened');
    } catch (e) {
      debugPrint('Analytics setup skipped: $e');
    }
  }

  /// Logs an allowlisted event with strictly non-PII parameters only.
  Future<void> logEvent(
    String name, {
    String? partnerCode,
    String? method,
  }) async {
    if (!_enabled || _analytics == null || !allowedEvents.contains(name)) {
      return;
    }
    try {
      final params = <String, Object>{};
      if (partnerCode != null && partnerCode.isNotEmpty) {
        params['partner_code'] = partnerCode;
      }
      if (method != null && method.isNotEmpty) {
        params['method'] = method;
      }
      await _analytics!.logEvent(
        name: name,
        parameters: params.isEmpty ? null : params,
      );
    } catch (e) {
      debugPrint('Analytics log skipped: $e');
    }
  }
}
