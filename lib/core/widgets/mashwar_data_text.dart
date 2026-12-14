import 'package:flutter/material.dart';

/// True when the first strong character in [value] is Arabic.
///
/// Seed and API content mixes scripts: an Arabic street address can sit in an
/// English card, and a Latin city name can sit in an Arabic one. The string's
/// own direction, not the UI locale, decides how it is laid out.
bool isArabicLed(String? value) {
  if (value == null) return false;
  for (final rune in value.runes) {
    if ((rune >= 0x0620 && rune <= 0x064A) ||
        (rune >= 0x0660 && rune <= 0x066F) ||
        (rune >= 0x066E && rune <= 0x06D3) ||
        (rune >= 0x0750 && rune <= 0x077F) ||
        (rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      return true;
    }
    final isLatin = (rune >= 0x0041 && rune <= 0x005A) ||
        (rune >= 0x0061 && rune <= 0x007A);
    if (isLatin) return false;
  }
  return false;
}

/// Text direction for a data value, from the value itself.
TextDirection dataDirection(String? value) =>
    isArabicLed(value) ? TextDirection.rtl : TextDirection.ltr;

/// A data string (address, name, vehicle, route) laid out in its own
/// direction and aligned to that direction's edge, so an Arabic run sits
/// right-aligned inside English chrome instead of reading ragged-left.
///
/// Chrome stays in the UI locale: labels, units and dates go through plain
/// `Text`. Only stored values come through here.
class MashwarDataText extends StatelessWidget {
  const MashwarDataText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
    this.alignEnd = true,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;

  /// Align to the run's own trailing edge. Set false for inline use inside a
  /// Row where the parent already positions the text.
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final direction = dataDirection(text);
    final widget = Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : overflow,
      textDirection: direction,
      textAlign: direction == TextDirection.rtl ? TextAlign.right : TextAlign.left,
      locale: direction == TextDirection.rtl
          ? const Locale('ar')
          : Localizations.maybeLocaleOf(context),
    );
    if (!alignEnd) return widget;
    return Align(
      alignment: direction == TextDirection.rtl
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: widget,
    );
  }
}

/// A clock time in the UI locale. Seed and API times arrive with one
/// meridiem; the screen's locale decides which one is shown, so an Arabic
/// ص never lands inside an English date.
String localizeClock(String raw, bool isAr) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  if (isAr) {
    return trimmed.replaceAll('AM', 'ص').replaceAll('PM', 'م');
  }
  return trimmed.replaceAll('ص', 'AM').replaceAll('م', 'PM');
}
