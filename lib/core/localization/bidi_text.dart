/// Bidi isolation for interpolated values.
///
/// A string is laid out in one base direction: the direction of the Text it
/// sits in. When that string interpolates a value written in the other
/// direction (an Arabic place name inside an English sentence, a Latin city
/// name inside an Arabic one, or a number and a meridiem next to either), the
/// neutral characters around the value - quotes, brackets, hyphens, digits -
/// are placed by the paragraph's rules, not the value's. The result reads
/// scrambled: `Pickup: "350".` with the Arabic name pushed to the end, or
/// `7:30 (15 د) م` instead of `7:30 م (15 د)`.
///
/// Wrapping the value in first-strong isolates (U+2068 ... U+2069) makes the
/// paragraph treat it as one self-contained run, so it keeps its own order and
/// its punctuation stays with it. Both locales use this: English text
/// interpolating Arabic, and Arabic text interpolating Latin or a number.
String bidiIsolate(Object? value) {
  final text = value?.toString() ?? '';
  if (text.isEmpty) return text;
  return '\u2068$text\u2069';
}
