/// Normalizes legacy Qatar city, district, and route strings (from cached
/// browser `SharedPreferences` or pre-existing Firestore documents) into
/// canonical Saudi Arabia equivalents.
class KsaCityNormalizer {
  KsaCityNormalizer._();

  /// Exact Arabic & English legacy Qatar location mappings to Saudi Arabia.
  static const Map<String, String> _exactMap = {
    // Arabic
    'الدوحة': 'الرياض',
    'بلدية الدوحة': 'منطقة الرياض',
    'لوسيل': 'كافد',
    'مدينة لوسيل': 'كافد',
    'الخور': 'الدمام',
    'الوكرة': 'الخبر',
    'الريان': 'جدة',
    'الخليج الغربي': 'العليا',
    'اللؤلؤة': 'الدرعية',
    'اللؤلؤة قطر': 'الدرعية',
    'كتارا': 'بوليفارد الرياض',
    'مسيعيد': 'الجبيل',
    'دخان': 'ينبع',
    'الشمال': 'تبوك',
    'الشيحانية': 'القصيم',
    'مشيرب': 'العليا',
    'السد': 'الملز',
    'سوق واقف': 'الدرعية',
    'مطار حمد الدولي': 'مطار الملك خالد الدولي',
    'قطر': 'السعودية',
    'دولة قطر': 'المملكة العربية السعودية',

    // English (stored lowercase for case-insensitive lookup)
    'doha': 'الرياض',
    'lusail': 'كافد',
    'lusail city': 'كافد',
    'al khor': 'الدمام',
    'al-khor': 'الدمام',
    'khor': 'الدمام',
    'al wakrah': 'الخبر',
    'al-wakrah': 'الخبر',
    'wakrah': 'الخبر',
    'al rayyan': 'جدة',
    'al-rayyan': 'جدة',
    'rayyan': 'جدة',
    'west bay': 'العليا',
    'the pearl': 'الدرعية',
    'the pearl-qatar': 'الدرعية',
    'the pearl qatar': 'الدرعية',
    'katara': 'بوليفارد الرياض',
    'mesaieed': 'الجبيل',
    'dukhan': 'ينبع',
    'al shamal': 'تبوك',
    'al-shamal': 'تبوك',
    'al shahaniya': 'القصيم',
    'shahaniya': 'القصيم',
    'msheireb': 'العليا',
    'al sadd': 'الملز',
    'souq waqif': 'الدرعية',
    'hamad international airport': 'مطار الملك خالد الدولي',
    'qatar': 'السعودية',
    'state of qatar': 'المملكة العربية السعودية',
  };

  /// Ordered replacement pairs (longest phrases first) for substring
  /// normalization inside compound location labels (e.g. "الدوحة، قطر" or
  /// "West Bay, Doha").
  static final List<(RegExp, String)> _tokenReplacements = _buildReplacements();

  static List<(RegExp, String)> _buildReplacements() {
    final entries = _exactMap.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));
    final list = <(RegExp, String)>[];
    for (final entry in entries) {
      final key = entry.key;
      final isAscii = RegExp(r'^[\x00-\x7F]+$').hasMatch(key);
      final escaped = RegExp.escape(key);
      if (isAscii) {
        list.add((
          RegExp('(?<![A-Za-z0-9])$escaped(?![A-Za-z0-9])',
              caseSensitive: false),
          entry.value,
        ));
      } else {
        list.add((
          RegExp('(?<![\\u0600-\\u06FF])$escaped(?![\\u0600-\\u06FF])'),
          entry.value,
        ));
      }
    }
    return list;
  }

  /// Route separator regex matching `←`, `→`, `↔`, `—`, `–`, `->`, `<-`,
  /// spaced `-`, and Arabic-adjacent `-` without splitting English hyphenated
  /// names like `Al-Ahsa` or `Hafar Al-Batin`.
  static final RegExp _routeSeparatorRegex = RegExp(
    r'(\s*(?:←|→|↔|—|–|->|<-)\s*|\s+-\s+|(?<=[\u0600-\u06FF])-(?=[\u0600-\u06FF]))',
  );

  /// Returns `true` if [raw] matches or contains a legacy Qatar city, district,
  /// or country name.
  static bool isLegacyQatarLocation(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    if (_exactMap.containsKey(trimmed) ||
        _exactMap.containsKey(trimmed.toLowerCase())) {
      return true;
    }
    for (final (pattern, _) in _tokenReplacements) {
      if (pattern.hasMatch(trimmed)) {
        return true;
      }
    }
    return false;
  }

  /// Normalizes a single city, district, or location label from legacy Qatar
  /// names to Saudi Arabia equivalents. Returns [raw] trimmed (or unchanged if
  /// empty) when no legacy Qatar token is present.
  static String normalizeCity(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return raw;

    final directAr = _exactMap[trimmed];
    if (directAr != null) return directAr;

    final directEn = _exactMap[trimmed.toLowerCase()];
    if (directEn != null) return directEn;

    var result = trimmed;
    for (final (pattern, replacement) in _tokenReplacements) {
      if (pattern.hasMatch(result)) {
        result = result.replaceAll(pattern, replacement);
      }
    }
    return result;
  }

  /// Convenience helper for nullable city fields in data models.
  static String? normalizeNullableCity(String? raw) {
    if (raw == null) return null;
    if (raw.trim().isEmpty) return raw;
    return normalizeCity(raw);
  }

  /// Normalizes every city segment in a route string such as
  /// `'الدوحة ← الخور'` -> `'الرياض ← الدمام'`, preserving the original
  /// separator (`←`, `→`, `↔`, `-`, `—`).
  static String normalizeRoute(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return raw;

    final matches = _routeSeparatorRegex.allMatches(trimmed).toList();
    if (matches.isEmpty) {
      return normalizeCity(trimmed);
    }

    final buffer = StringBuffer();
    var cursor = 0;
    for (final match in matches) {
      final segment = trimmed.substring(cursor, match.start);
      buffer.write(normalizeCity(segment));
      buffer.write(match.group(0)!);
      cursor = match.end;
    }
    if (cursor <= trimmed.length) {
      buffer.write(normalizeCity(trimmed.substring(cursor)));
    }
    return buffer.toString();
  }
}
