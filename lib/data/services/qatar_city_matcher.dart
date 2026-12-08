/// Shared Saudi Arabia (KSA) region, city, and logistics hub alias matcher.
///
/// Used across [RidesProvider], [BoardProvider], and [AlertsProvider] to ensure
/// consistent bilingual (Arabic/English) corridor and alert matching.
class QatarCityMatcher {
  QatarCityMatcher._();

  static const Map<String, List<String>> cityAliases = {
    'الرياض': [
      'riyadh',
      'الرياض',
      'العليا',
      'الملز',
      'olaya',
      'malaz',
      'وسط الرياض',
    ],
    'كافد': ['kafd', 'كافد', 'مركز الملك عبدالله المالي'],
    'الدرعية': ['diriyah', 'الدرعية', 'بجيري'],
    'الصناعية الثانية': [
      '2nd industrial city',
      'second industrial',
      'industrial',
      'الصناعية الثانية',
      'الصناعية',
      'المنطقة الصناعية',
    ],
    'جدة': ['jeddah', 'جدة', 'جده', 'الكورنيش', 'أبحر'],
    'مكة المكرمة': ['makkah', 'mecca', 'مكة المكرمة', 'مكة', 'مكه'],
    'المدينة المنورة': ['madinah', 'medina', 'المدينة المنورة', 'المدينة'],
    'الدمام': ['dammam', 'الدمام', 'الشرقية'],
    'الخبر': ['al khobar', 'khobar', 'الخبر'],
    'الظهران': ['dhahran', 'الظهران', 'أرامكو'],
    'الجبيل': ['jubail', 'الجبيل', 'الجبيل الصناعية'],
    'الأحساء': ['al-ahsa', 'ahsa', 'hofuf', 'الأحساء', 'الاحساء', 'الهفوف'],
    'الطائف': ['taif', 'الطائف', 'الطايف'],
    'القصيم': ['qassim', 'buraydah', 'القصيم', 'بريدة', 'عنيزة'],
    'أبها': ['abha', 'أبها', 'ابها', 'خميس مشيط', 'عسير'],
    'تبوك': ['tabuk', 'تبوك'],
    'نيوم': ['neom', 'نيوم', 'ذا لاين'],
    'ينبع': ['yanbu', 'ينبع', 'ينبع الصناعية'],
    'حائل': ['hail', 'حائل', 'حايل'],
    'مطار الملك خالد الدولي': [
      'king khalid international airport',
      'ruh',
      'riyadh airport',
      'مطار الملك خالد الدولي',
      'مطار الرياض',
      'المطار',
    ],
    'مطار الملك عبدالعزيز الدولي': [
      'king abdulaziz international airport',
      'jed',
      'jeddah airport',
      'مطار الملك عبدالعزيز الدولي',
      'مطار جدة',
    ],
  };

  /// Checks whether two city strings refer to the same canonical Saudi city/area.
  static bool areCitiesEquivalent(String a, String b) {
    final cleanA = a.trim().toLowerCase();
    final cleanB = b.trim().toLowerCase();
    if (cleanA.isEmpty || cleanB.isEmpty) return false;
    if (cleanA == cleanB) return true;

    for (final entry in cityAliases.entries) {
      final group = <String>{
        entry.key.toLowerCase(),
        ...entry.value.map((v) => v.toLowerCase()),
      };
      if (group.contains(cleanA) && group.contains(cleanB)) {
        return true;
      }
    }
    return false;
  }

  /// Checks whether [query] matches any candidate city/area field using bilingual aliases.
  static bool matchesCityField(String query, List<String?> candidates) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    final expandedQueries = <String>{q};
    for (final entry in cityAliases.entries) {
      if (entry.key.toLowerCase().contains(q) ||
          entry.value.any((alias) => alias.contains(q) || q.contains(alias))) {
        expandedQueries.add(entry.key.toLowerCase());
        expandedQueries.addAll(entry.value.map((e) => e.toLowerCase()));
      }
    }

    for (final raw in candidates) {
      if (raw == null || raw.trim().isEmpty) continue;
      final candidate = raw.trim().toLowerCase();
      for (final token in expandedQueries) {
        if (candidate.contains(token) || token.contains(candidate)) {
          return true;
        }
      }
    }
    return false;
  }
}
