import '../../data/models/ride_model.dart';

/// Absolute label for a trip: "الاثنين 12 ديسمبر · 7:30 ص".
///
/// Trip cards used to print the stored relative label ("غداً"), which never
/// ages: a completed trip kept saying "tomorrow". Once [RideModel.departureAt]
/// is known, print the real date instead.
String tripDateLabel(RideModel ride, {required bool isArabic}) {
  final at = ride.departureAt?.toLocal();
  if (at == null) {
    return '${ride.departureDate} · ${ride.departureTime}';
  }
  const weekdaysAr = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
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
  const weekdaysEn = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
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
  final hour24 = at.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  final suffix = hour24 < 12 ? (isArabic ? 'ص' : 'AM') : (isArabic ? 'م' : 'PM');
  final weekday = isArabic ? weekdaysAr[at.weekday - 1] : weekdaysEn[at.weekday - 1];
  final month = isArabic ? monthsAr[at.month - 1] : monthsEn[at.month - 1];
  return '$weekday ${at.day} $month · $hour12:$minute $suffix';
}
