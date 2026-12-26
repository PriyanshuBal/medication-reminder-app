import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/services/app_update_service.dart';
import 'package:medication_reminder_app/services/partner_attribution_service.dart';
import 'package:medication_reminder_app/services/telemetry_service.dart';

void main() {
  group('AppUpdateService.isNewerVersion', () {
    test('detects strictly newer semantic versions', () {
      expect(AppUpdateService.isNewerVersion('1.0.1', '1.0.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('v1.2.0', '1.1.9'), isTrue);
      expect(AppUpdateService.isNewerVersion('2.0.0', '1.9.9+42'), isTrue);
    });

    test('returns false for equal or older versions', () {
      expect(AppUpdateService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('v1.0.0', '1.0.0+12'), isFalse);
      expect(AppUpdateService.isNewerVersion('0.9.9', '1.0.0'), isFalse);
    });
  });

  group('PartnerAttributionService.normalizeAndValidate', () {
    test('accepts and normalizes valid non-PII partner codes', () {
      expect(
        PartnerAttributionService.normalizeAndValidate(' clinic01 '),
        equals('CLINIC01'),
      );
      expect(
        PartnerAttributionService.normalizeAndValidate('pharm_west-2'),
        equals('PHARM_WEST-2'),
      );
    });

    test('rejects invalid, empty, or overly long codes', () {
      expect(PartnerAttributionService.normalizeAndValidate(''), isNull);
      expect(PartnerAttributionService.normalizeAndValidate('ab'), isNull);
      expect(
        PartnerAttributionService.normalizeAndValidate('user@example.com'),
        isNull,
      );
      expect(
        PartnerAttributionService.normalizeAndValidate('A' * 30),
        isNull,
      );
    });
  });

  group('TelemetryService allowlist privacy guard', () {
    test('contains only expected non-PII onboarding and core action events', () {
      expect(TelemetryService.allowedEvents, contains('app_opened'));
      expect(TelemetryService.allowedEvents, contains('onboarding_auth_shown'));
      expect(TelemetryService.allowedEvents, contains('auth_signed_in'));
      expect(TelemetryService.allowedEvents, contains('medication_added'));
      expect(TelemetryService.allowedEvents, contains('dose_logged'));
      expect(TelemetryService.allowedEvents, contains('pdf_exported'));
      expect(
        TelemetryService.allowedEvents,
        contains('partner_code_attributed'),
      );
      for (final event in TelemetryService.allowedEvents) {
        expect(event.contains('name'), isFalse);
        expect(event.contains('email'), isFalse);
        expect(event.contains('phone'), isFalse);
        expect(event.contains('dose_time'), isFalse);
      }
    });
  });
}
