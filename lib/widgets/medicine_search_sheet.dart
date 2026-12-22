import 'dart:async';
import 'package:flutter/material.dart';
import '../services/medicine_database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import '../widgets/medication_icon.dart';

class MedicineSearchSheet extends StatefulWidget {
  const MedicineSearchSheet({super.key});

  static Future<MedicineLookupResult?> show(BuildContext context) {
    return showModalBottomSheet<MedicineLookupResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const MedicineSearchSheet(),
    );
  }

  @override
  State<MedicineSearchSheet> createState() => _MedicineSearchSheetState();
}

class _MedicineSearchSheetState extends State<MedicineSearchSheet> {
  final MedicineDatabaseService _dbService = MedicineDatabaseService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  List<MedicineLookupResult> _results = [];
  bool _isSearching = false;
  bool _hasSearched = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = [];
        _isSearching = false;
        _hasSearched = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final list = await _dbService.searchByName(trimmed);
      if (!mounted) return;
      setState(() {
        _results = list;
        _isSearching = false;
        _hasSearched = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BreathingGlowDot(color: accent, size: 7),
                  const SizedBox(width: 8),
                  Text(
                    'DATABASE // INDIA DB + OPENFDA + RXTERMS',
                    style: AppTheme.hudLabelStyle(
                      context,
                      fontSize: 10.2,
                      color: accent,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search (e.g., Telma CT 40, Dolo 650, Pan 40)...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: _onQueryChanged,
              ),
              const SizedBox(height: 12),
              if (_isSearching)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!_hasSearched)
                Expanded(
                  child: Center(
                    child: Text(
                      'Start typing at least 2 characters to search official FDA & NIH drug databases.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else if (_results.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      'No matches found. You can still enter the medication manually.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _results[index];
                      return GlassHudCard(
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
                                    item.displaySubtitle,
                                    maxLines: 1,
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
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
