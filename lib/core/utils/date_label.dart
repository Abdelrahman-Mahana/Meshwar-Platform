/// "12 Dec" / "١٢ ديسمبر" style labels for a stored timestamp.
///
/// Card headers print the real date a thing happened instead of a relative
/// word that never ages. Returns null when the timestamp is unknown so the
/// caller can leave the slot empty rather than print a placeholder.
String? shortDateLabel(DateTime? at, {required bool isArabic}) {
  final local = at?.toLocal();
  if (local == null) return null;
  const monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  const monthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = isArabic ? monthsAr[local.month - 1] : monthsEn[local.month - 1];
  return '${local.day} $month';
}
