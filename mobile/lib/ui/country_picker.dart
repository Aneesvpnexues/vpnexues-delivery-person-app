import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';

import 'design.dart';

/// Shared country selector button whose search dialog hides pinned favorites
/// while filtering so only matching countries appear in search results.
class CountryCodeButton extends StatelessWidget {
  const CountryCodeButton({
    super.key,
    required this.selectedIso,
    required this.fallbackDialCode,
    required this.favoriteIsoCodes,
    required this.onChanged,
  });

  final String selectedIso;
  final String fallbackDialCode;
  final List<String> favoriteIsoCodes;
  final ValueChanged<CountryCode> onChanged;

  CountryCode _resolveSelected(BuildContext context) {
    final upper = selectedIso.toUpperCase();
    for (final raw in codes) {
      if ((raw['code'] ?? '').toUpperCase() == upper) {
        return CountryCode.fromJson(raw).localize(context);
      }
    }
    return CountryCode.fromJson(codes.first).localize(context);
  }

  Future<void> _openDialog(BuildContext context) async {
    final selected = await showDialog<CountryCode>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => _CountrySearchDialog(
        favoriteIsoCodes: favoriteIsoCodes,
      ),
    );
    if (selected != null) {
      onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _resolveSelected(context);
    final flagUri = current.flagUri;
    final dialCode = current.dialCode ?? fallbackDialCode;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDialog(context),
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (flagUri != null && flagUri.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Image.asset(
                  flagUri,
                  package: 'country_code_picker',
                  width: 20,
                  height: 15,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                dialCode,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: C.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountrySearchEntry {
  const _CountrySearchEntry({
    required this.country,
    required this.englishName,
  });

  final CountryCode country;
  final String englishName;

  bool matches(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    final qDigits = q.replaceAll('+', '');
    final code = (country.code ?? '').toLowerCase();
    final dial = (country.dialCode ?? '').toLowerCase();
    final localName = (country.name ?? '').toLowerCase();
    return localName.contains(q) ||
        englishName.toLowerCase().contains(q) ||
        code.contains(q) ||
        dial.contains(q) ||
        (qDigits.isNotEmpty && dial.replaceAll('+', '').contains(qDigits));
  }
}

class _CountrySearchDialog extends StatefulWidget {
  const _CountrySearchDialog({required this.favoriteIsoCodes});

  final List<String> favoriteIsoCodes;

  @override
  State<_CountrySearchDialog> createState() => _CountrySearchDialogState();
}

class _CountrySearchDialogState extends State<_CountrySearchDialog> {
  final _searchCtrl = TextEditingController();
  late List<_CountrySearchEntry> _all;
  late List<_CountrySearchEntry> _favorites;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _all = const [];
    _favorites = const [];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _all = codes
        .map(
          (raw) => _CountrySearchEntry(
            country: CountryCode.fromJson(raw).localize(context),
            englishName: raw['name'] ?? '',
          ),
        )
        .toList(growable: false);

    final favOrder = widget.favoriteIsoCodes
        .map((c) => c.toUpperCase())
        .toList(growable: false);
    final favs = <_CountrySearchEntry>[];
    for (final iso in favOrder) {
      for (final entry in _all) {
        if ((entry.country.code ?? '').toUpperCase() == iso) {
          favs.add(entry);
          break;
        }
      }
    }
    _favorites = favs;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = _query.trim();
    final isSearching = trimmed.isNotEmpty;
    final filtered = isSearching
        ? _all.where((e) => e.matches(trimmed)).toList(growable: false)
        : _all;

    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: size.width * 0.9,
        height: size.height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Select Country',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: C.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20, color: C.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search country or calling code',
                  hintStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8A978F),
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: Color(0xFF718078),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 46,
                    minHeight: 48,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF7F9F5),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFDCE4D9)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF247947),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'No country found',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          color: C.muted,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 12),
                      children: [
                        if (!isSearching && _favorites.isNotEmpty) ...[
                          for (final f in _favorites) _buildRow(f.country),
                          const Divider(height: 16, indent: 20, endIndent: 20),
                        ],
                        for (final e in filtered) _buildRow(e.country),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(CountryCode c) {
    return InkWell(
      onTap: () => Navigator.of(context).pop(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            if (c.flagUri != null && c.flagUri!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Image.asset(
                  c.flagUri!,
                  package: 'country_code_picker',
                  width: 24,
                  height: 18,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(
                c.toLongString(),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: C.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
