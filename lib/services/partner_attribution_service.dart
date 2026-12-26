import 'package:shared_preferences/shared_preferences.dart';

/// Stores an optional, non-PII partner attribution code (e.g. `CLINIC01`, `PHARM12`)
/// to attribute installs without collecting any personal or health data.
class PartnerAttributionService {
  PartnerAttributionService._();
  static final PartnerAttributionService instance =
      PartnerAttributionService._();

  static const String _codeKey = 'partner_attribution_code_v1';
  static final RegExp _validPattern = RegExp(r'^[A-Z0-9_-]{3,24}$');

  static String? normalizeAndValidate(String raw) {
    final normalized = raw.trim().toUpperCase();
    if (!_validPattern.hasMatch(normalized)) return null;
    return normalized;
  }

  Future<String?> loadPartnerCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_codeKey);
  }

  Future<String?> savePartnerCode(String raw) async {
    final valid = normalizeAndValidate(raw);
    if (valid == null) return null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_codeKey, valid);
    return valid;
  }
}
