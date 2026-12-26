import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/medication.dart';
import 'indian_medicines_catalog.dart';

class MedicineLookupResult {
  const MedicineLookupResult({
    required this.name,
    required this.dosage,
    required this.unit,
    required this.form,
    required this.source,
    this.genericName = '',
    this.manufacturer = '',
    this.barcode = '',
    this.instructions = '',
  });

  final String name;
  final String genericName;
  final String dosage;
  final String unit;
  final MedicationForm form;
  final String manufacturer;
  final String barcode;
  final String instructions;
  final String source;

  String get displaySubtitle {
    final parts = <String>[];
    if (dosage.isNotEmpty) {
      parts.add('$dosage $unit'.trim());
    }
    parts.add(form.label);
    if (manufacturer.isNotEmpty) {
      parts.add(manufacturer);
    }
    return parts.join(' • ');
  }
}

/// Free, zero-API-key medicine database client combining:
/// - **OpenFDA Drug NDC API** (official FDA barcode / NDC / drug lookup)
/// - **NIH RxTerms Clinical Tables API** (fast live name autocomplete)
/// - **Open Food Facts API** (fallback for OTC supplements & retail barcodes)
class MedicineDatabaseService {
  MedicineDatabaseService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 8);

  /// Maps free-text dosage form labels from FDA / RxTerms into [MedicationForm].
  static MedicationForm parseForm(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('capsule') || lower.contains('softgel')) {
      return MedicationForm.capsule;
    }
    if (lower.contains('inhal') || lower.contains('aerosol')) {
      return MedicationForm.inhaler;
    }
    if (lower.contains('drop') ||
        lower.contains('ophthalmic') ||
        lower.contains('otic')) {
      return MedicationForm.drops;
    }
    if (lower.contains('inject') ||
        lower.contains('syringe') ||
        lower.contains('parenteral')) {
      return MedicationForm.injection;
    }
    if (lower.contains('liquid') ||
        lower.contains('syrup') ||
        lower.contains('solution') ||
        lower.contains('suspension') ||
        lower.contains('elixir')) {
      return MedicationForm.liquid;
    }
    return MedicationForm.tablet;
  }

  /// Parses strength strings like `"500 mg"`, `"10mg/5mL"`, or `"1000 IU"`.
  static ({String dosage, String unit}) parseStrength(String raw) {
    final match = RegExp(
      r'([0-9]+(?:\.[0-9]+)?)\s*(mg|mcg|g|ml|mL|IU|iu|%|units?|unit)?',
    ).firstMatch(raw.trim());
    if (match == null) {
      return (dosage: '', unit: 'mg');
    }
    final number = match.group(1) ?? '';
    final unit = (match.group(2) ?? 'mg').trim();
    return (dosage: number, unit: unit.isEmpty ? 'mg' : unit);
  }

  /// Generates candidate NDC strings from a scanned UPC-12 / EAN-13 / NDC code.
  static List<String> buildNdcCandidates(String rawCode) {
    final trimmed = rawCode.trim();
    if (trimmed.contains('-')) return [trimmed];
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const [];

    final candidates = <String>{trimmed};
    // Strip EAN-13 leading 0 -> UPC-12
    var core = digits;
    if (core.length == 13 && core.startsWith('0')) {
      core = core.substring(1);
    }
    // Strip UPC-12 leading indicator & trailing check digit -> 10-digit NDC
    if (core.length == 12) {
      core = core.substring(1, 11);
    }
    if (core.length == 10) {
      // Standard FDA 10-digit NDC dash layouts: 4-4-2, 5-3-2, 5-4-1
      candidates.add(
        '${core.substring(0, 4)}-${core.substring(4, 8)}-${core.substring(8, 10)}',
      );
      candidates.add(
        '${core.substring(0, 5)}-${core.substring(5, 8)}-${core.substring(8, 10)}',
      );
      candidates.add(
        '${core.substring(0, 5)}-${core.substring(5, 9)}-${core.substring(9, 10)}',
      );
    } else if (core.length == 11) {
      // 11-digit HIPAA NDC (5-4-2)
      candidates.add(
        '${core.substring(0, 5)}-${core.substring(5, 9)}-${core.substring(9, 11)}',
      );
    }
    if (digits.length >= 8) {
      // Also try product NDC prefix (first 8 or 9 digits).
      candidates.add(core);
    }
    return candidates.toList();
  }

  /// Looks up a medicine by scanned barcode (UPC/EAN/NDC) using OpenFDA,
  /// falling back to Open Food Facts for retail supplements & vitamins.
  Future<MedicineLookupResult?> lookupByBarcode(String barcode) async {
    final cleanCode = barcode.trim();
    if (cleanCode.isEmpty) return null;

    // 1. Try OpenFDA NDC exact package/product matches.
    for (final candidate in buildNdcCandidates(cleanCode)) {
      if (!candidate.contains('-')) continue;
      final found = await _queryOpenFdaNdc(candidate, originalBarcode: cleanCode);
      if (found != null) return found;
    }

    // 2. Fallback: Open Food Facts (handles many OTC vitamins/supplements & non-US barcodes).
    final off = await _queryOpenFoodFacts(cleanCode);
    if (off != null) return off;

    return null;
  }

  Future<MedicineLookupResult?> _queryOpenFdaNdc(
    String ndc, {
    required String originalBarcode,
  }) async {
    final parts = ndc.split('-');
    final productNdc =
        parts.length >= 2 ? '${parts[0]}-${parts[1]}' : ndc;

    final queries = [
      'packaging.package_ndc:"$ndc"',
      'product_ndc:"$productNdc"',
    ];

    for (final q in queries) {
      try {
        final uri = Uri.https(
          'api.fda.gov',
          '/drug/ndc.json',
          {'search': q, 'limit': '1'},
        );
        final res = await _client.get(uri).timeout(_timeout);
        if (res.statusCode != 200) continue;
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final results = decoded['results'] as List<dynamic>? ?? const [];
        if (results.isEmpty) continue;
        return _parseOpenFdaItem(
          Map<String, dynamic>.from(results.first as Map),
          barcode: originalBarcode,
        );
      } catch (e) {
        debugPrint('OpenFDA NDC lookup error: $e');
      }
    }
    return null;
  }

  Future<MedicineLookupResult?> _queryOpenFoodFacts(String barcode) async {
    try {
      final digits = barcode.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length < 8) return null;
      final uri = Uri.https(
        'world.openfoodfacts.org',
        '/api/v2/product/$digits.json',
        {'fields': 'product_name,brands,quantity,generic_name'},
      );
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      if (decoded['status'] != 1) return null;
      final product =
          Map<String, dynamic>.from(decoded['product'] as Map? ?? {});
      final name = (product['product_name'] as String? ?? '').trim();
      if (name.isEmpty) return null;
      final quantity = (product['quantity'] as String? ?? '').trim();
      final strength = parseStrength(name.isNotEmpty ? '$name $quantity' : '');
      return MedicineLookupResult(
        name: name,
        genericName: (product['generic_name'] as String? ?? '').trim(),
        dosage: strength.dosage,
        unit: strength.unit,
        form: parseForm('$name $quantity'),
        manufacturer: (product['brands'] as String? ?? '').trim(),
        barcode: barcode,
        source: 'OpenFoodFacts',
      );
    } catch (e) {
      debugPrint('OpenFoodFacts lookup error: $e');
      return null;
    }
  }

  /// Searches medicines by name using our **offline Indian Medicines Catalog**
  /// first (instant matches for Telma CT 40, Dolo 650, Pan 40, etc.), then
  /// merges live results from **NIH RxTerms** and **OpenFDA NDC**.
  Future<List<MedicineLookupResult>> searchByName(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    final results = <MedicineLookupResult>[];
    final seen = <String>{};

    // 1. Instant offline Indian medicines catalog matches first.
    for (final item in IndianMedicinesCatalog.search(trimmed)) {
      final key =
          '${item.name.toLowerCase()}_${item.dosage}_${item.form.key}';
      if (seen.add(key)) {
        results.add(item);
      }
    }

    // 2. Live online NIH RxTerms + OpenFDA NDC + NLM RxNorm matches.
    final fetched = await Future.wait([
      _searchRxTerms(trimmed),
      _searchOpenFdaByName(trimmed),
      _searchRxNorm(trimmed),
    ]);

    for (final list in fetched) {
      for (final item in list) {
        final key =
            '${item.name.toLowerCase()}_${item.dosage}_${item.form.key}';
        if (seen.add(key)) {
          results.add(item);
        }
      }
    }

    return results.take(40).toList();
  }

  /// Parses raw OCR text captured from a medicine strip/box into candidate
  /// [MedicineLookupResult] entries (offline Indian DB + best-effort fallback
  /// extracted from the scanned text).
  Future<List<MedicineLookupResult>> matchOcrText(String rawText) async {
    final clean = rawText.trim();
    if (clean.isEmpty) return const [];

    final matches = <MedicineLookupResult>[];
    final seen = <String>{};

    for (final item in IndianMedicinesCatalog.matchOcrText(clean)) {
      final key =
          '${item.name.toLowerCase()}_${item.dosage}_${item.form.key}';
      if (seen.add(key)) matches.add(item);
    }

    // Also try querying online APIs using the most prominent line/token.
    final lines = clean
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 3 && RegExp(r'[a-zA-Z]{3,}').hasMatch(l))
        .toList();

    if (lines.isNotEmpty) {
      final queryLine = lines.first.length > 32
          ? lines.first.substring(0, 32)
          : lines.first;
      final online = await Future.wait([
        _searchRxTerms(queryLine),
        _searchOpenFdaByName(queryLine),
        _searchRxNorm(queryLine),
      ]);
      for (final list in online) {
        for (final item in list) {
          final key =
              '${item.name.toLowerCase()}_${item.dosage}_${item.form.key}';
          if (seen.add(key)) matches.add(item);
        }
      }
    }

    // Fallback: build a direct auto-fill entry from OCR strength/form/text.
    if (matches.isEmpty && lines.isNotEmpty) {
      final strength = parseStrength(clean);
      matches.add(
        MedicineLookupResult(
          name: lines.first,
          dosage: strength.dosage,
          unit: strength.unit,
          form: parseForm(clean),
          source: 'OCR Text',
        ),
      );
    }

    return matches.take(8).toList();
  }

  Future<List<MedicineLookupResult>> _searchRxTerms(String query) async {
    try {
      final uri = Uri.https(
        'clinicaltables.nlm.nih.gov',
        '/api/rxterms/v3/search',
        {
          'terms': query,
          'ef': 'STRENGTHS_AND_FORMS,DISPLAY_NAME',
          'maxList': '12',
        },
      );
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as List<dynamic>;
      if (decoded.length < 3) return const [];

      final names = (decoded[1] as List<dynamic>? ?? const []);
      final extra = Map<String, dynamic>.from(decoded[2] as Map? ?? {});
      final strengthsLists =
          extra['STRENGTHS_AND_FORMS'] as List<dynamic>? ?? const [];

      final out = <MedicineLookupResult>[];
      for (var i = 0; i < names.length; i++) {
        final rawName = (names[i] as String? ?? '').trim();
        if (rawName.isEmpty) continue;
        final strengthsRaw = i < strengthsLists.length
            ? (strengthsLists[i] as List<dynamic>? ?? const [])
            : const [];
        final firstStrength = strengthsRaw.isNotEmpty
            ? (strengthsRaw.first as String? ?? '')
            : '';
        final parsed = parseStrength(firstStrength);
        final form = parseForm('$rawName $firstStrength');
        final cleanName = rawName.split('(').first.trim();

        out.add(
          MedicineLookupResult(
            name: cleanName.isEmpty ? rawName : cleanName,
            genericName: rawName,
            dosage: parsed.dosage,
            unit: parsed.unit,
            form: form,
            source: 'NIH RxTerms',
          ),
        );
      }
      return out;
    } catch (e) {
      debugPrint('RxTerms search error: $e');
      return const [];
    }
  }

  Future<List<MedicineLookupResult>> _searchRxNorm(String query) async {
    try {
      final uri = Uri.https(
        'rxnav.nlm.nih.gov',
        '/REST/drugs.json',
        {'name': query},
      );
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final group = decoded['drugGroup'] as Map<String, dynamic>?;
      final conceptGroups = group?['conceptGroup'] as List<dynamic>? ?? const [];
      final out = <MedicineLookupResult>[];
      for (final cg in conceptGroups) {
        if (cg is! Map) continue;
        final props = cg['conceptProperties'] as List<dynamic>? ?? const [];
        for (final prop in props) {
          if (prop is! Map) continue;
          final rawName = (prop['name'] as String? ?? '').trim();
          final synonym = (prop['synonym'] as String? ?? '').trim();
          if (rawName.isEmpty) continue;
          final display = synonym.isNotEmpty ? synonym : rawName;
          final strength = parseStrength(display);
          out.add(
            MedicineLookupResult(
              name: display,
              genericName: rawName,
              dosage: strength.dosage,
              unit: strength.unit,
              form: parseForm(display),
              source: 'Directory',
            ),
          );
          if (out.length >= 16) return out;
        }
      }
      return out;
    } catch (e) {
      debugPrint('RxNorm search error: $e');
      return const [];
    }
  }

  Future<List<MedicineLookupResult>> _searchOpenFdaByName(String query) async {
    try {
      final sanitized = query.replaceAll('"', '').trim();
      final uri = Uri.https(
        'api.fda.gov',
        '/drug/ndc.json',
        {
          'search': 'brand_name:"$sanitized"* OR generic_name:"$sanitized"*',
          'limit': '15',
        },
      );
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final items = decoded['results'] as List<dynamic>? ?? const [];
      return items
          .map(
            (e) => _parseOpenFdaItem(
              Map<String, dynamic>.from(e as Map),
              barcode: '',
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('OpenFDA name search error: $e');
      return const [];
    }
  }

  MedicineLookupResult _parseOpenFdaItem(
    Map<String, dynamic> item, {
    required String barcode,
  }) {
    final brand = (item['brand_name'] as String? ?? '').trim();
    final generic = (item['generic_name'] as String? ?? '').trim();
    final name = brand.isNotEmpty ? brand : generic;
    final dosageForm = (item['dosage_form'] as String? ?? '').trim();
    final manufacturer = (item['labeler_name'] as String? ?? '').trim();
    final routeList = item['route'] as List<dynamic>? ?? const [];
    final route = routeList.isNotEmpty ? routeList.first.toString() : '';

    final ingredients = item['active_ingredients'] as List<dynamic>? ?? const [];
    var strengthRaw = '';
    if (ingredients.isNotEmpty) {
      final first = Map<String, dynamic>.from(ingredients.first as Map);
      strengthRaw = (first['strength'] as String? ?? '').trim();
    }
    final parsed = parseStrength(strengthRaw);

    return MedicineLookupResult(
      name: name.isEmpty ? 'Unknown Medication' : _titleCase(name),
      genericName: generic,
      dosage: parsed.dosage,
      unit: parsed.unit,
      form: parseForm(dosageForm),
      manufacturer: manufacturer,
      barcode: barcode,
      instructions: route.isNotEmpty ? 'Route: ${_titleCase(route)}' : '',
      source: 'OpenFDA',
    );
  }

  String _titleCase(String input) {
    if (input.isEmpty) return input;
    return input
        .toLowerCase()
        .split(' ')
        .map(
          (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}',
        )
        .join(' ');
  }
}
