/// Normalizes search text (R-3): trims, collapses repeated whitespace and
/// ignores case. Arabic is matched the way people type it: short vowels and
/// the tatweel are ignored, the alef forms count as one letter, and ta
/// marbuta and alef maqsura match ha and ya (the same rule as the server's
/// `normalize_search_text`, which also drops titles for duplicate checks).
///
/// Pure Dart, so the listings engine, the design system's searchable pickers
/// and the dashboards all match text the same way.
String normalizeSearchText(String text) => text
    .trim()
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'\s+'), ' ')
    .toLowerCase();
