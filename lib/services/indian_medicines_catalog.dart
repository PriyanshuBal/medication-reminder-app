import '../models/medication.dart';
import 'medicine_database_service.dart';

/// Curated offline index of commonly prescribed Indian medicines & OTC brands
/// (covers brands missing from US-centric OpenFDA / NIH RxTerms databases, such
/// as Telma CT 40, Dolo 650, Pan 40, Glycomet, Shelcal, Thyronorm, etc.).
class IndianMedicinesCatalog {
  IndianMedicinesCatalog._();

  static const List<MedicineLookupResult> _entries = [
    // Blood pressure & cardiac
    MedicineLookupResult(
      name: 'Telma CT 40/12.5',
      genericName: 'Telmisartan 40 mg + Chlorthalidone 12.5 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      instructions: 'Take once daily as prescribed',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma CT 40/6.25',
      genericName: 'Telmisartan 40 mg + Chlorthalidone 6.25 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      instructions: 'Take once daily as prescribed',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma 40',
      genericName: 'Telmisartan',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma 20',
      genericName: 'Telmisartan',
      dosage: '20',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma 80',
      genericName: 'Telmisartan',
      dosage: '80',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma H',
      genericName: 'Telmisartan 40 mg + Hydrochlorothiazide 12.5 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telma AM',
      genericName: 'Telmisartan 40 mg + Amlodipine 5 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Glenmark',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telmikind 40',
      genericName: 'Telmisartan',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Mankind',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Telmikind CT 40',
      genericName: 'Telmisartan 40 mg + Chlorthalidone 12.5 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Mankind',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Amlong 5',
      genericName: 'Amlodipine',
      dosage: '5',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Micro Labs',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Amlokind 5',
      genericName: 'Amlodipine',
      dosage: '5',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Mankind',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Concor 5',
      genericName: 'Bisoprolol',
      dosage: '5',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Merck',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Metpure XL 25',
      genericName: 'Metoprolol Succinate',
      dosage: '25',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Emcure',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Metolar XR 50',
      genericName: 'Metoprolol',
      dosage: '50',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Cipla',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Ecosprin 75',
      genericName: 'Aspirin',
      dosage: '75',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'USV',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Ecosprin AV 75/20',
      genericName: 'Aspirin 75 mg + Atorvastatin 20 mg',
      dosage: '75',
      unit: 'mg',
      form: MedicationForm.capsule,
      manufacturer: 'USV',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Atorva 10',
      genericName: 'Atorvastatin',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Zydus',
      instructions: 'Take at night',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Atorva 20',
      genericName: 'Atorvastatin',
      dosage: '20',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Zydus',
      instructions: 'Take at night',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Rosuvas 10',
      genericName: 'Rosuvastatin',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Sun Pharma',
      instructions: 'Take at night',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Cilacar 10',
      genericName: 'Cilnidipine',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'J.B. Chemicals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Arkamin',
      genericName: 'Clonidine',
      dosage: '100',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'Torrent',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Lasix 40',
      genericName: 'Furosemide',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Sanofi',
      source: 'India DB',
    ),

    // Fever, pain & cold
    MedicineLookupResult(
      name: 'Dolo 650',
      genericName: 'Paracetamol',
      dosage: '650',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Micro Labs',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Crocin Advance 500',
      genericName: 'Paracetamol',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'GSK',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Calpol 500',
      genericName: 'Paracetamol',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'GSK',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Calpol 250 Syrup',
      genericName: 'Paracetamol Oral Suspension',
      dosage: '5',
      unit: 'ml',
      form: MedicationForm.liquid,
      manufacturer: 'GSK',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Combiflam',
      genericName: 'Ibuprofen 400 mg + Paracetamol 325 mg',
      dosage: '400',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Sanofi',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Voveran SR 100',
      genericName: 'Diclofenac Sodium',
      dosage: '100',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Novartis',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Meftal Spas',
      genericName: 'Mefenamic Acid + Dicyclomine',
      dosage: '250',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Blue Cross',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Zerodol SP',
      genericName: 'Aceclofenac + Paracetamol + Serratiopeptidase',
      dosage: '100',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Ipca',
      instructions: 'Take after food',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Sinarest New',
      genericName: 'Paracetamol + Phenylephrine + Chlorpheniramine',
      dosage: '1',
      unit: 'tablet',
      form: MedicationForm.tablet,
      manufacturer: 'Centaur',
      source: 'India DB',
    ),

    // Acidity & gastro
    MedicineLookupResult(
      name: 'Pan 40',
      genericName: 'Pantoprazole',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Alkem',
      instructions: 'Take before breakfast',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Pan D',
      genericName: 'Pantoprazole 40 mg + Domperidone 30 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.capsule,
      manufacturer: 'Alkem',
      instructions: 'Take before breakfast',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Pantocid 40',
      genericName: 'Pantoprazole',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Sun Pharma',
      instructions: 'Take on empty stomach',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Pantocid DSR',
      genericName: 'Pantoprazole 40 mg + Domperidone 30 mg',
      dosage: '40',
      unit: 'mg',
      form: MedicationForm.capsule,
      manufacturer: 'Sun Pharma',
      instructions: 'Take before meals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Omez 20',
      genericName: 'Omeprazole',
      dosage: '20',
      unit: 'mg',
      form: MedicationForm.capsule,
      manufacturer: 'Dr. Reddy\'s',
      instructions: 'Take before breakfast',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Rantac 150',
      genericName: 'Ranitidine',
      dosage: '150',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'J.B. Chemicals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Digene Gel',
      genericName: 'Antacid Oral Suspension',
      dosage: '10',
      unit: 'ml',
      form: MedicationForm.liquid,
      manufacturer: 'Abbott',
      instructions: 'Take after meals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Gelusil MPS',
      genericName: 'Aluminium Hydroxide + Magnesium Hydroxide + Simethicone',
      dosage: '10',
      unit: 'ml',
      form: MedicationForm.liquid,
      manufacturer: 'Pfizer',
      instructions: 'Take after meals',
      source: 'India DB',
    ),

    // Diabetes
    MedicineLookupResult(
      name: 'Glycomet 500',
      genericName: 'Metformin',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'USV',
      instructions: 'Take with meals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Glycomet GP 1',
      genericName: 'Glimepiride 1 mg + Metformin 500 mg',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'USV',
      instructions: 'Take before breakfast',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Glycomet GP 2',
      genericName: 'Glimepiride 2 mg + Metformin 500 mg',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'USV',
      instructions: 'Take before breakfast',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Januvia 100',
      genericName: 'Sitagliptin',
      dosage: '100',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'MSD',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Forxiga 10',
      genericName: 'Dapagliflozin',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'AstraZeneca',
      source: 'India DB',
    ),

    // Thyroid
    MedicineLookupResult(
      name: 'Thyronorm 25',
      genericName: 'Levothyroxine Sodium',
      dosage: '25',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'Abbott',
      instructions: 'Take on empty stomach in the morning',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Thyronorm 50',
      genericName: 'Levothyroxine Sodium',
      dosage: '50',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'Abbott',
      instructions: 'Take on empty stomach in the morning',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Thyronorm 75',
      genericName: 'Levothyroxine Sodium',
      dosage: '75',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'Abbott',
      instructions: 'Take on empty stomach in the morning',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Thyronorm 100',
      genericName: 'Levothyroxine Sodium',
      dosage: '100',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'Abbott',
      instructions: 'Take on empty stomach in the morning',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Eltroxin 50',
      genericName: 'Levothyroxine Sodium',
      dosage: '50',
      unit: 'mcg',
      form: MedicationForm.tablet,
      manufacturer: 'GSK',
      instructions: 'Take on empty stomach in the morning',
      source: 'India DB',
    ),

    // Antibiotics
    MedicineLookupResult(
      name: 'Augmentin 625 Duo',
      genericName: 'Amoxicillin 500 mg + Clavulanic Acid 125 mg',
      dosage: '625',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'GSK',
      instructions: 'Take with meals to reduce stomach upset',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Azithral 500',
      genericName: 'Azithromycin',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Alembic',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Taxim O 200',
      genericName: 'Cefixime',
      dosage: '200',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Alkem',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Moxikind CV 625',
      genericName: 'Amoxicillin 500 mg + Clavulanic Acid 125 mg',
      dosage: '625',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Mankind',
      source: 'India DB',
    ),

    // Allergy & respiratory
    MedicineLookupResult(
      name: 'Montair LC',
      genericName: 'Montelukast 10 mg + Levocetirizine 5 mg',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Cipla',
      instructions: 'Take at night',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Allegra 120',
      genericName: 'Fexofenadine',
      dosage: '120',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Sanofi',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Cetzine 10',
      genericName: 'Cetirizine',
      dosage: '10',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'GSK',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Asthalin Inhaler',
      genericName: 'Salbutamol',
      dosage: '100',
      unit: 'mcg',
      form: MedicationForm.inhaler,
      manufacturer: 'Cipla',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Budecort 200 Inhaler',
      genericName: 'Budesonide',
      dosage: '200',
      unit: 'mcg',
      form: MedicationForm.inhaler,
      manufacturer: 'Cipla',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Benadryl Cough Syrup',
      genericName: 'Diphenhydramine + Ammonium Chloride',
      dosage: '5',
      unit: 'ml',
      form: MedicationForm.liquid,
      manufacturer: 'J&J',
      source: 'India DB',
    ),

    // Vitamins & supplements
    MedicineLookupResult(
      name: 'Shelcal 500',
      genericName: 'Calcium 500 mg + Vitamin D3 250 IU',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Torrent',
      instructions: 'Take after meals',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Neurobion Forte',
      genericName: 'Vitamin B Complex + B12',
      dosage: '1',
      unit: 'tablet',
      form: MedicationForm.tablet,
      manufacturer: 'P&G Health',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Becosules Z',
      genericName: 'Vitamin B Complex + Vitamin C + Zinc',
      dosage: '1',
      unit: 'capsule',
      form: MedicationForm.capsule,
      manufacturer: 'Pfizer',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Evion 400',
      genericName: 'Vitamin E',
      dosage: '400',
      unit: 'mg',
      form: MedicationForm.capsule,
      manufacturer: 'P&G Health',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Limcee 500',
      genericName: 'Vitamin C (Ascorbic Acid)',
      dosage: '500',
      unit: 'mg',
      form: MedicationForm.tablet,
      manufacturer: 'Abbott',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Uprise D3 60K',
      genericName: 'Cholecalciferol (Vitamin D3)',
      dosage: '60000',
      unit: 'IU',
      form: MedicationForm.capsule,
      manufacturer: 'Alkem',
      instructions: 'Usually taken once weekly after a meal',
      source: 'India DB',
    ),
    MedicineLookupResult(
      name: 'Refresh Tears',
      genericName: 'Carboxymethylcellulose Eye Drops',
      dosage: '1',
      unit: 'drop',
      form: MedicationForm.drops,
      manufacturer: 'Allergan',
      source: 'India DB',
    ),
  ];

  static String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Searches Indian brands by substring, normalized text (so `Telma-CT`,
  /// `TelmaCT40`, or OCR typos like `Telmi CT 40` still match), and generic name.
  static List<MedicineLookupResult> search(String query) {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    final normQuery = _normalize(trimmed);
    final tokens = trimmed
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 2)
        .toList();

    final scored = <({MedicineLookupResult item, int score})>[];
    for (final entry in _entries) {
      final normName = _normalize(entry.name);
      final normGeneric = _normalize(entry.genericName);
      final lowerAll = '${entry.name} ${entry.genericName}'.toLowerCase();

      var score = 0;
      if (normName.startsWith(normQuery)) {
        score += 100;
      } else if (normName.contains(normQuery)) {
        score += 75;
      } else if (normGeneric.contains(normQuery)) {
        score += 55;
      }

      if (tokens.isNotEmpty) {
        var matchedTokens = 0;
        for (final t in tokens) {
          if (lowerAll.contains(t)) {
            matchedTokens++;
            score += 20;
          }
        }
        if (matchedTokens == tokens.length) {
          score += 30;
        }
      }

      if (score > 0) {
        scored.add((item: entry, score: score));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.item).take(12).toList();
  }

  /// Matches raw multi-line OCR text from a medicine strip/box against the
  /// Indian medicines catalog.
  static List<MedicineLookupResult> matchOcrText(String rawText) {
    if (rawText.trim().isEmpty) return const [];
    final normFull = _normalize(rawText);
    final scored = <({MedicineLookupResult item, int score})>[];

    for (final entry in _entries) {
      final brandTokens = entry.name
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((t) => t.length >= 2)
          .toList();
      final genericFirst = entry.genericName
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .firstWhere((t) => t.length >= 4, orElse: () => '');

      var score = 0;
      if (brandTokens.isNotEmpty && normFull.contains(_normalize(entry.name))) {
        score += 120;
      }
      var hit = 0;
      for (final tok in brandTokens) {
        if (normFull.contains(tok)) {
          hit++;
          score += 25;
        }
      }
      if (genericFirst.isNotEmpty && normFull.contains(genericFirst)) {
        score += 40;
      }
      if (score >= 40 || (brandTokens.length == 1 && hit == 1)) {
        scored.add((item: entry, score: score));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.item).take(6).toList();
  }
}
