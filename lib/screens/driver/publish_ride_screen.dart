import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/trip_stop_planner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_chip.dart';
import '../../core/widgets/mashwar_text_field.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/admin_platform_models.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/user_model.dart';
import '../../state/admin_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/rides_provider.dart';
import '../auth/id_verification_screen.dart';
import '../home/city_search_modal.dart';
import '../home/date_time_picker_sheet.dart';
import 'driver_onboarding_screens.dart';

class PublishRideScreen extends StatefulWidget {
  const PublishRideScreen({super.key});

  static DateTime? resolveDepartureAt(
    String datePart,
    String timePart, {
    DateTime? now,
  }) =>
      _PublishRideScreenState.resolveDepartureAt(
        datePart,
        timePart,
        now: now,
      );

  @override
  State<PublishRideScreen> createState() => _PublishRideScreenState();
}

class _PublishRideScreenState extends State<PublishRideScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213754);

  int _currentStep = 1; // 1..3
  bool _isPublished = false;
  bool _isPublishing = false;
  double _swapTurns = 0.0;

  // Step 1: Route & Schedule
  String _fromCity = 'الرياض';
  String _toCity = 'الدمام';
  String? _stopover;
  String _date = 'غداً · صباحاً 7:30 ص';
  String _flexibility = '± 15 د';
  bool _isCustomFlex = false;
  final TextEditingController _customFlexController = TextEditingController();
  String? _step1Error;

  // Step 2: Empty Seats & Parcels Along Route
  int _seatsCount = 3; // 1..6
  final TextEditingController _priceController =
      TextEditingController(text: '35');
  String? _priceError;

  bool _acceptParcels = true;
  String _maxParcelSize = 'small'; // 'envelope', 'small', 'medium', 'other'
  int _cargoWeightKg = 30; // 15, 30, 40 kg
  final TextEditingController _customParcelSizeController =
      TextEditingController();
  final TextEditingController _parcelFeeController =
      TextEditingController(text: '25');
  String? _parcelFeeError;

  // Step 3: Preferences & Notes
  int _maxDetourMinutes = 15; // +5, +10, +15, +20 min
  bool _instantBooking = false;
  bool _ladiesOnly = false;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _priceController.addListener(_handleLivePricingChange);
    _parcelFeeController.addListener(_handleLivePricingChange);
  }

  void _handleLivePricingChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _priceController.removeListener(_handleLivePricingChange);
    _parcelFeeController.removeListener(_handleLivePricingChange);
    _customFlexController.dispose();
    _customParcelSizeController.dispose();
    _priceController.dispose();
    _parcelFeeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static const List<String> _weekdayKeysAr = [
    'اثنين',
    'ثلاثاء',
    'اربعاء',
    'خميس',
    'جمعه',
    'سبت',
    'احد',
  ];
  static const List<String> _weekdayKeysEn = [
    'mon',
    'tue',
    'wed',
    'thu',
    'fri',
    'sat',
    'sun',
  ];
  static const List<String> _monthKeysAr = [
    'يناير',
    'فبراير',
    'مارس',
    'ابريل',
    'مايو',
    'يونيو',
    'يوليو',
    'اغسطس',
    'سبتمبر',
    'اكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  static const List<String> _monthKeysEn = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];

  static String _normalizeLabel(String input) {
    var out = input.toLowerCase();
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(ar[i], '$i');
    }
    return out
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
  }

  /// Resolves the real departure [DateTime] from the human date/time labels
  /// picked in the wizard (`اليوم`/`غداً`/weekday name/`weekday N month` +
  /// `7:30 ص`), so the 30-minute departure reminder can fire automatically.
  /// Returns `null` when the labels cannot be resolved (e.g. "Any time").
  @visibleForTesting
  static DateTime? resolveDepartureAt(
    String datePart,
    String timePart, {
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    final direct = RidesProvider.parseDateTimeLabels(
      departureDate: datePart,
      departureTime: timePart,
      now: ref,
    );
    if (direct != null) return direct;

    final today = DateTime(ref.year, ref.month, ref.day);
    final norm = _normalizeLabel(datePart);
    DateTime? base;

    final dayMatch = RegExp(r'(\d{1,2})').firstMatch(norm);
    int? monthIdx;
    for (var i = 0; i < 12; i++) {
      if (norm.contains(_monthKeysAr[i]) ||
          norm.contains(_monthKeysEn[i])) {
        monthIdx = i + 1;
        break;
      }
    }
    if (dayMatch != null) {
      final d = int.parse(dayMatch.group(1)!);
      if (monthIdx != null) {
        var candidate = DateTime(today.year, monthIdx, d);
        if (candidate.isBefore(today)) {
          candidate = DateTime(today.year + 1, monthIdx, d);
        }
        if (candidate.day == d) base = candidate;
      } else {
        var candidate = DateTime(today.year, today.month, d);
        if (candidate.isBefore(today)) {
          candidate = DateTime(today.year, today.month + 1, d);
        }
        if (candidate.day == d) base = candidate;
      }
    } else {
      int? weekday;
      for (var i = 0; i < 7; i++) {
        if (norm.contains(_weekdayKeysAr[i]) ||
            norm.contains(_weekdayKeysEn[i])) {
          weekday = i + 1;
          break;
        }
      }
      if (weekday != null) {
        final delta = (weekday - today.weekday) % 7;
        base = today.add(Duration(days: delta));
      }
    }
    if (base == null) return null;

    var resolved = RidesProvider.parseDateTimeLabels(
      departureDate: 'today',
      departureTime: timePart,
      now: base,
    );
    if (resolved != null &&
        resolved.isBefore(ref) &&
        dayMatch == null &&
        base == today) {
      // Same weekday as today but the time already passed -> next week.
      resolved = resolved.add(const Duration(days: 7));
    }
    return resolved;
  }

  Future<void> _selectCity({
    required bool isFrom,
    bool isStopover = false,
  }) async {
    final isAr = context.isArabic;
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CitySearchModal(
          title: isStopover
              ? (isAr ? 'محطة توقف في الطريق' : 'Stopover City')
              : isFrom
                  ? (isAr ? 'نقطة الانطلاق' : 'Departure City')
                  : (isAr ? 'وجهة السفر' : 'Destination City'),
          initialValue: isStopover
              ? _stopover
              : (isFrom ? _fromCity : _toCity),
        ),
      ),
    );
    if (selected != null && selected.trim().isNotEmpty && mounted) {
      setState(() {
        if (isStopover) {
          _stopover = selected.trim();
        } else if (isFrom) {
          _fromCity = selected.trim();
        } else {
          _toCity = selected.trim();
        }
        _step1Error = null;
      });
    }
  }

  void _swapCities() {
    setState(() {
      _swapTurns += 0.5;
      final tmp = _fromCity;
      _fromCity = _toCity;
      _toCity = tmp;
      _step1Error = null;
    });
  }

  Future<void> _selectDateTime() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DateTimePickerSheet(
        selectedDay: 'غداً',
        selectedTime: 'صباحاً 5-12',
        onApply: (day, time) {
          if (mounted) {
            setState(() {
              _date = '$day · $time';
              _step1Error = null;
            });
          }
        },
      ),
    );
  }

  bool _validateStep1(bool isAr) {
    if (_fromCity.trim().isEmpty ||
        _toCity.trim().isEmpty ||
        _fromCity.trim() == _toCity.trim()) {
      setState(() {
        _step1Error = isAr
            ? 'يرجى تحديد نقطة انطلاق ووجهة مختلفتين للمسار'
            : 'Origin and destination must be different';
      });
      return false;
    }
    final parts = _date.split('·');
    final datePart = parts.isNotEmpty ? parts.first.trim() : _date;
    final timePart = parts.length > 1 ? parts.last.trim() : '7:30 ص';
    final departureAt = resolveDepartureAt(datePart, timePart);
    if (departureAt != null &&
        departureAt
            .isBefore(DateTime.now().subtract(const Duration(minutes: 2)))) {
      setState(() {
        _step1Error = isAr
            ? 'لا يمكن اختيار وقت انطلاق في الماضي. يرجى اختيار موعد قادم.'
            : 'Departure time cannot be in the past. Please choose an upcoming time.';
      });
      return false;
    }
    setState(() => _step1Error = null);
    return true;
  }

  AdminProvider? _tryReadAdmin(BuildContext context, {bool listen = false}) {
    try {
      return Provider.of<AdminProvider?>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  AdminServiceDefinition? _findService(AdminProvider? admin, String code) {
    if (admin == null) return null;
    for (final s in admin.servicesCatalog) {
      if (s.code == code || s.id == 'svc_$code') return s;
    }
    return null;
  }

  bool _validateStep2(bool isAr) {
    final admin = _tryReadAdmin(context);
    final seatsSvc = _findService(admin, 'shared_seats');
    final parcelSvc = _findService(admin, 'doc_parcel');

    final int minSeatPrice =
        (seatsSvc != null && seatsSvc.minFeeQar > 0) ? seatsSvc.minFeeQar : 5;
    final int maxSeatPrice = (seatsSvc != null && seatsSvc.maxFeeQar >= minSeatPrice)
        ? seatsSvc.maxFeeQar
        : 2000;
    final int minParcelFee =
        (parcelSvc != null && parcelSvc.minFeeQar > 0) ? parcelSvc.minFeeQar : 5;
    final int maxParcelFee =
        (parcelSvc != null && parcelSvc.maxFeeQar >= minParcelFee)
            ? parcelSvc.maxFeeQar
            : 2000;

    final parsedSeatPrice = int.tryParse(_priceController.text.trim());
    if (parsedSeatPrice == null ||
        parsedSeatPrice < minSeatPrice ||
        parsedSeatPrice > maxSeatPrice) {
      setState(() {
        _priceError = isAr
            ? 'أدخل مساهمة مقعد بين $minSeatPrice و $maxSeatPrice ر.س'
            : 'Enter a seat contribution between $minSeatPrice and $maxSeatPrice SAR';
      });
      return false;
    }
    if (_acceptParcels) {
      final parsedParcelFee = int.tryParse(_parcelFeeController.text.trim());
      if (parsedParcelFee == null ||
          parsedParcelFee < minParcelFee ||
          parsedParcelFee > maxParcelFee) {
        setState(() {
          _priceError = null;
          _parcelFeeError = isAr
              ? 'أدخل رسوم توصيل الطرد بين $minParcelFee و $maxParcelFee ر.س'
              : 'Enter a parcel fee between $minParcelFee and $maxParcelFee SAR';
        });
        return false;
      }
    }
    setState(() {
      _priceError = null;
      _parcelFeeError = null;
    });
    return true;
  }

  Future<void> _showDriverVerificationGateDialog(bool isAr) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? _saudiSurfaceDark : _saudiSurfaceLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(Icons.verified_user_outlined,
                color: isDark ? Colors.white : _saudiNavy),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isAr ? 'مطلوب توثيق الهوية والمركبة' : 'Verification Required',
                  style: AppTypography.title(
                    color: isDark ? Colors.white : _saudiNavy,
                  ).copyWith(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isAr
              ? 'لحماية الركاب، يجب رفع الهوية الوطنية / الإقامة ورخص القيادة وموافقة إدارة رفيقك قبل نشر الرحلات.'
              : 'For passenger safety, please submit your National ID / Iqama and driver documents for Rafeeqak Admin approval before publishing live trips.',
          style: AppTypography.bodySecondary(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const IdVerificationScreen(isOnboarding: false),
                ),
              );
            },
            child: Text(isAr ? 'توثيق الهوية (National ID)' : 'Verify National ID'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const DriverVerificationStepsScreen(),
                ),
              );
            },
            child: Text(isAr ? 'توثيق السائق' : 'Driver KYC'),
          ),
        ],
      ),
    );
  }

  Future<void> _nextOrPublish(bool isAr) async {
    if (_isPublishing) return;
    if (_currentStep == 1) {
      if (_validateStep1(isAr)) {
        setState(() => _currentStep = 2);
      }
      return;
    }
    if (_currentStep == 2) {
      if (_validateStep2(isAr)) {
        setState(() => _currentStep = 3);
      }
      return;
    }

    if (!_validateStep1(isAr)) {
      setState(() => _currentStep = 1);
      return;
    }
    if (!_validateStep2(isAr)) {
      setState(() => _currentStep = 2);
      return;
    }

    final auth = context.read<AuthProvider>();
    final rides = context.read<RidesProvider>();
    final board = Provider.of<BoardProvider?>(context, listen: false);
    final admin = _tryReadAdmin(context);
    final seatsSvc = _findService(admin, 'shared_seats');
    final allowsLadiesOnly = seatsSvc?.allowsLadiesOnly ?? true;
    final effectiveLadiesOnly = allowsLadiesOnly && _ladiesOnly;

    final isVerifiedDriver = auth.user.isVerified &&
        auth.user.idVerificationStatus == IdVerificationStatus.verified;
    if (AppEnvironment.isFirebaseRuntimeActive && !isVerifiedDriver) {
      await _showDriverVerificationGateDialog(isAr);
      return;
    }

    final seatPrice = int.tryParse(_priceController.text.trim()) ?? 35;
    final parcelFee =
        _acceptParcels ? (int.tryParse(_parcelFeeController.text.trim()) ?? 25) : 0;
    final parts = _date.split('·');
    final datePart = parts.isNotEmpty ? parts.first.trim() : _date;
    final timePart = parts.length > 1 ? parts.last.trim() : '7:30 ص';
    final DateTime? departureAt = resolveDepartureAt(datePart, timePart);
    final extraNoteParts = <String>[
      isAr
          ? 'أقصى انحراف مقبول: +$_maxDetourMinutes د'
          : 'Max Detour: +$_maxDetourMinutes min',
      if (_acceptParcels)
        isAr
            ? 'سعة الأمتعة والطرود: $_cargoWeightKg كجم'
            : 'Cargo Capacity: $_cargoWeightKg kg',
      if (_isCustomFlex && _customFlexController.text.trim().isNotEmpty)
        isAr
            ? 'مرونة الانطلاق: ${_customFlexController.text.trim()}'
            : 'Flexibility: ${_customFlexController.text.trim()}',
      if (_acceptParcels &&
          _maxParcelSize == 'other' &&
          _customParcelSizeController.text.trim().isNotEmpty)
        isAr
            ? 'حجم الطرد المسموح: ${_customParcelSizeController.text.trim()}'
            : 'Custom Parcel Size: ${_customParcelSizeController.text.trim()}',
      if (_notesController.text.trim().isNotEmpty) _notesController.text.trim(),
    ];
    final cleanNotes = extraNoteParts.join(' · ');
    final safeParcelSizeCode =
        _maxParcelSize == 'other' ? 'medium' : _maxParcelSize;

    setState(() => _isPublishing = true);
    try {
      final createdRide = await rides.publishRideAsync(
        driverId: auth.user.id.isNotEmpty ? auth.user.id : null,
        driverName: auth.user.fullName,
        driverCar: auth.driverFormattedCar,
        driverPhone: auth.user.phone,
        fromCity: _fromCity,
        toCity: _toCity,
        stopoverCity: _stopover,
        pickupPoint: isAr ? 'نقطة تجمع $_fromCity' : '$_fromCity Main Hub',
        dropoffPoint: isAr ? 'مركز $_toCity' : '$_toCity Dropoff',
        departureTime: timePart,
        departureDate: datePart,
        departureAt: departureAt,
        availableSeats: _seatsCount,
        pricePerSeat: seatPrice,
        acceptsParcels: _acceptParcels,
        parcelPrice: parcelFee,
        maxParcelSize: _acceptParcels ? safeParcelSizeCode : null,
        notes: cleanNotes.isNotEmpty ? cleanNotes : null,
        isLadiesOnly: effectiveLadiesOnly,
        isInstantBooking: _instantBooking,
        isVerified: auth.user.isVerified,
      );

      board?.postAd(
        type: BoardAdType.rideOffer,
        fromCity: _fromCity,
        toCity: _toCity,
        stopoverCity: _stopover,
        timeText: isAr
            ? '$_date · $_seatsCount مقاعد شاغرة'
            : '$_date · $_seatsCount empty seats',
        description: _acceptParcels
            ? (isAr
                ? 'مسافر بمقاعد شاغرة ويقبل توصيل طرود خفيفة في طريقه ($parcelFee ر.س للطرد)'
                : 'Traveler with empty seats & accepts parcels along route ($parcelFee SAR)')
            : (isAr
                ? 'رحلة تشاركية مباشرة · $_seatsCount مقاعد متاحة'
                : 'Direct shared trip · $_seatsCount seats available'),
        priceOrBudget: seatPrice,
        authorName: auth.user.fullName.trim().length >= 2
            ? auth.user.fullName
            : null,
        authorId: auth.user.id.isNotEmpty ? auth.user.id : null,
        maxParcelSize: _acceptParcels ? safeParcelSizeCode : null,
        seatsNeeded: _seatsCount,
        notes: cleanNotes.isNotEmpty ? cleanNotes : null,
        isLadiesOnly: effectiveLadiesOnly,
        isVerified: auth.user.isVerified,
        isProviderOffer: true,
        serviceSubTagAr:
            _acceptParcels ? 'مقاعد + طرود بالطريق' : '$_seatsCount مقاعد شاغرة',
        serviceSubTagEn:
            _acceptParcels ? 'Seats + Parcels' : '$_seatsCount Empty Seats',
        linkedRideId: createdRide.id,
        expiresAt: createdRide.departureAt,
      );

      if (!mounted) return;
      setState(() {
        _isPublishing = false;
        _isPublished = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      final errStr = e.toString().toLowerCase();
      final isPermDenied = errStr.contains('permission-denied') ||
          errStr.contains('permission_denied') ||
          errStr.contains('unverified');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPermDenied
                ? (isAr
                    ? 'تعذّر نشر الرحلة: يتطلب النشر توثيق هويتك واعتماد حساب السائق من الإدارة.'
                    : 'Unable to publish trip: Admin-verified identity & driver approval are required.')
                : (isAr
                    ? 'تعذّر نشر الرحلة حالياً. يرجى المحاولة مرة أخرى.'
                    : 'Could not publish trip right now. Please try again.'),
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _parcelSizeLabel(String code, bool isAr) {
    switch (code) {
      case 'envelope':
        return isAr ? 'ظرف مستندات' : 'Document Envelope';
      case 'medium':
        return isAr ? 'صندوق متوسط' : 'Medium Box';
      case 'other':
        final custom = _customParcelSizeController.text.trim();
        if (custom.isNotEmpty) return custom;
        return isAr ? 'حجم مخصص' : 'Custom Size';
      case 'small':
      default:
        return isAr ? 'حقيبة صغيرة' : 'Small Bag';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;

    if (_isPublished) {
      return _buildPublishedView(context, isAr);
    }

    final stepTitles = isAr
        ? [
            '1. المسار والموعد',
            '2. المقاعد والطرود على الطريق',
            '3. التفضيلات والنشر',
          ]
        : [
            '1. Route & Schedule',
            '2. Seats & Route Parcels',
            '3. Preferences & Publish',
          ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 10),
          child: IconButton(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: canvasBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: titleColor,
                size: 17,
              ),
            ),
            onPressed: () {
              if (_currentStep > 1) {
                setState(() => _currentStep--);
              } else {
                Navigator.of(context).pop();
              }
            },
          ),
        ),
        title: Row(
          children: [
            const MashwarServicePillarIcon(
              pillar: MashwarServicePillar.sharedTrips,
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isAr ? 'انشر رحلتك للمسافرين والطرود' : 'Publish Traveler Trip',
                  maxLines: 1,
                  style: AppTypography.title(color: titleColor).copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: surfaceBg,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: MashwarWizardStepHeader(
                    currentStep: _currentStep,
                    stepTitles: stepTitles,
                    isAr: isAr,
                  ),
                ),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimens.space16),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _buildStepBody(isAr),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: [
                      if (_currentStep > 1) ...[
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: titleColor,
                            backgroundColor: surfaceBg,
                            side: BorderSide(
                              color: borderColor,
                              width: 1.0,
                            ),
                            minimumSize: const Size(88, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => setState(() => _currentStep--),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr ? 'السابق' : 'Back',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: MashwarButton(
                          key: _currentStep == 3
                              ? const ValueKey('publish_trip_submit_btn')
                              : ValueKey('publish_trip_next_$_currentStep'),
                          text: _currentStep == 3
                              ? (isAr ? 'انشر الرحلة الآن' : 'Publish Trip Now')
                              : (isAr ? 'التالي' : 'Next Step'),
                          isLoading: _isPublishing,
                          onPressed: _isPublishing
                              ? null
                              : () => _nextOrPublish(isAr),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(bool isAr) {
    switch (_currentStep) {
      case 1:
        return _buildStep1RouteAndTime(isAr);
      case 2:
        return _buildStep2SeatsAndParcels(isAr);
      case 3:
      default:
        return _buildStep3PreferencesAndSummary(isAr);
    }
  }

  Widget _buildStep1RouteAndTime(bool isAr) {
    final auth = context.watch<AuthProvider?>();
    final isVerifiedDriver = auth != null &&
        auth.user.isVerified &&
        auth.user.idVerificationStatus == IdVerificationStatus.verified;
    final showKycBanner = auth != null && !isVerifiedDriver;
    final quickTimes = isAr
        ? [
            'اليوم · مساءً 6:00 م',
            'غداً · صباحاً 7:30 ص',
            'غداً · عصراً 4:30 م',
            'الجمعة · صباحاً 8:00 ص',
          ]
        : [
            'Today · 6:00 PM',
            'Tomorrow · 7:30 AM',
            'Tomorrow · 4:30 PM',
            'Friday · 8:00 AM',
          ];

    return Column(
      key: const ValueKey('publish_step_1'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showKycBanner) ...[
          Container(
            key: const ValueKey('publish_ride_kyc_banner'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.goldSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.goldDark.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: AppColors.navy,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'مطلوب توثيق الهوية (National ID) قبل نشر الرحلة'
                                : 'Driver KYC Verification Required',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'أكمل توثيق الهوية الوطنية / الإقامة الآن حتى تتمكن من نشر رحلتك فوراً بعد إكمال الخطوات.'
                                : 'Verify your National ID / Iqama first so your trip can be published without interruption.',
                            style: AppTypography.bodySmall(
                              color: AppColors.textSecondary,
                            ).copyWith(fontSize: 12, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ElevatedButton.icon(
                    key: const ValueKey('publish_ride_kyc_verify_btn'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const IdVerificationScreen(isOnboarding: false),
                        ),
                      );
                    },
                    icon: const Icon(Icons.badge_outlined, size: 16),
                    label: Text(
                      isAr ? 'توثيق الهوية الآن' : 'Verify National ID Now',
                      style: AppTypography.label(color: Colors.white)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_step1Error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _step1Error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'خط سير الرحلة' : 'Trip Corridor',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.slateBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          _buildCityTapTile(
                            dotColor: AppColors.teal,
                            label: isAr ? 'من (نقطة الانطلاق)' : 'Origin City',
                            city: context.trCity(_fromCity),
                            onTap: () => _selectCity(isFrom: true),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Divider(
                              height: 1,
                              color: AppColors.slateBorder,
                            ),
                          ),
                          _buildCityTapTile(
                            dotColor: AppColors.navy,
                            isSquare: true,
                            label: isAr ? 'إلى (الوجهة)' : 'Destination City',
                            city: context.trCity(_toCity),
                            onTap: () => _selectCity(isFrom: false),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _swapCities,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.slateBorder),
                        ),
                        child: AnimatedRotation(
                          turns: _swapTurns,
                          duration: const Duration(milliseconds: 240),
                          child: const Icon(
                            Icons.swap_vert_rounded,
                            color: AppColors.navy,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(
                          color: AppColors.slateBorder,
                          width: 1.0,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () =>
                          _selectCity(isFrom: false, isStopover: true),
                      icon: const Icon(
                        Icons.add_location_alt_outlined,
                        size: 17,
                        color: AppColors.navy,
                      ),
                      label: Text(
                        _stopover != null
                            ? (isAr
                                ? 'محطة: ${context.trCity(_stopover!)}'
                                : 'Stopover: ${context.trCity(_stopover!)}')
                            : (isAr
                                ? '+ محطة مرور اختيارية'
                                : '+ Optional Stopover'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          color: AppColors.navy,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                  if (_stopover != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _stopover = null),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'موعد التحرك والمرونة' : 'Departure Schedule',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _selectDateTime,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: AppColors.navy,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _date,
                          style: AppTypography.body().copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      Text(
                        isAr ? 'تغيير' : 'Edit',
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: quickTimes.map((preset) {
                  final sel = _date == preset;
                  return ActionChip(
                    label: Text(preset),
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: sel ? FontWeight.w700 : FontWeight.w600,
                      color: sel ? Colors.white : AppColors.navy,
                      fontFamily: 'Cairo',
                    ),
                    backgroundColor: sel ? AppColors.navy : Colors.white,
                    side: BorderSide(
                      color: sel ? AppColors.navy : AppColors.slateBorder,
                    ),
                    onPressed: () => setState(() => _date = preset),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                isAr ? 'مرونة وقت الانطلاق' : 'Departure Flexibility',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final flex in [
                    isAr ? 'في الموعد' : 'Exact',
                    '± 15 د',
                    '± 30 د',
                  ])
                    MashwarChip(
                      label: flex,
                      isSelected: !_isCustomFlex && _flexibility == flex,
                      onTap: () => setState(() {
                        _isCustomFlex = false;
                        _flexibility = flex;
                      }),
                    ),
                  MashwarChip(
                    key: const ValueKey('publish_flex_other'),
                    label: isAr ? 'أخرى (تحديد)' : 'Other',
                    isSelected: _isCustomFlex,
                    onTap: () => setState(() {
                      _isCustomFlex = true;
                      _flexibility = isAr ? 'مرونة مخصصة' : 'Custom';
                    }),
                  ),
                ],
              ),
              if (_isCustomFlex) ...[
                const SizedBox(height: 10),
                MashwarTextField(
                  key: const ValueKey('publish_custom_flex_input'),
                  controller: _customFlexController,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  label: isAr
                      ? 'حدد مرونة وقت الانطلاق'
                      : 'Specify Departure Flexibility',
                  hint: isAr
                      ? 'مثال: مرن خلال ساعة أو بعد صلاة العصر'
                      : 'e.g. Flexible within 1 hour',
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2SeatsAndParcels(bool isAr) {
    final parcelSizePills = <({String code, String label, IconData icon})>[
      (
        code: 'envelope',
        label: isAr ? 'ظرف مستندات' : 'Document Envelope',
        icon: Icons.mail_outline_rounded,
      ),
      (
        code: 'small',
        label: isAr ? 'حقيبة صغيرة' : 'Small Bag',
        icon: Icons.shopping_bag_outlined,
      ),
      (
        code: 'medium',
        label: isAr ? 'صندوق متوسط' : 'Medium Box',
        icon: Icons.inventory_2_outlined,
      ),
      (
        code: 'other',
        label: isAr ? 'أخرى (حجم مخصص)' : 'Other (Custom)',
        icon: Icons.tune_rounded,
      ),
    ];

    return Column(
      key: const ValueKey('publish_step_2'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.event_seat_outlined,
                    color: AppColors.navy,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'المقاعد الشاغرة ومساهمة المقعد'
                          : 'Empty Seats & Seat Contribution',
                      style: AppTypography.title().copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                isAr ? 'عدد المقاعد المتاحة (1 إلى 6)' : 'Available Seats (1–6)',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(6, (idx) {
                  final seatVal = idx + 1;
                  final sel = _seatsCount == seatVal;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: idx < 5 ? 6 : 0),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _seatsCount = seatVal),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.navy : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: sel ? AppColors.navy : AppColors.slateBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$seatVal',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: sel ? Colors.white : AppColors.navy,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              MashwarTextField(
                controller: _priceController,
                label: isAr
                    ? 'مساهمة المقعد الواحد (5 - 2000 ر.س)'
                    : 'Seat Contribution (5 - 2000 SAR)',
                hint: '35',
                keyboardType: TextInputType.number,
                inputFormatters: [LengthLimitingTextInputFormatter(6)],
                errorText: _priceError,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ['15', '25', '35', '50', '75', '120'].map((val) {
                  final sel = _priceController.text.trim() == val;
                  return ActionChip(
                    label: Text('$val ${isAr ? "ر.س" : "SAR"}'),
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: sel ? FontWeight.w700 : FontWeight.w600,
                      color: sel ? Colors.white : AppColors.navy,
                      fontFamily: 'Cairo',
                    ),
                    backgroundColor: sel ? AppColors.navy : Colors.white,
                    side: BorderSide(
                      color: sel ? AppColors.navy : AppColors.slateBorder,
                    ),
                    onPressed: () => setState(() {
                      _priceController.text = val;
                      _priceError = null;
                    }),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Parcel-Along-Route Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _acceptParcels
                  ? AppColors.navy.withValues(alpha: 0.25)
                  : AppColors.slateBorder,
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const MashwarServicePillarIcon(
                    pillar: MashwarServicePillar.routeParcels,
                    size: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'وصّل طرداً أو طلباً خفيفاً في طريقك'
                              : 'Carry Parcels / Items Along Your Route',
                          style: AppTypography.title().copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isAr
                              ? 'استفد من مساحة سيارتك بتوصيل أمانة مفحوصة ومؤمّنة بكود OTP'
                              : 'Earn extra along your drive with OTP-verified light parcels',
                          style: AppTypography.bodySmall(
                            color: AppColors.textSecondary,
                          ).copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    key: const ValueKey('publish_accepts_parcels_switch'),
                    activeTrackColor: AppColors.teal,
                    value: _acceptParcels,
                    onChanged: (val) => setState(() => _acceptParcels = val),
                  ),
                ],
              ),
              if (_acceptParcels) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppColors.slateBorder),
                ),
                Text(
                  isAr
                      ? 'أقصى حجم طرد يمكنك استيعابه'
                      : 'Maximum Package Size Accepted',
                  style: AppTypography.label(color: AppColors.navy).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: parcelSizePills.map((item) {
                    final sel = _maxParcelSize == item.code;
                    return InkWell(
                      key: ValueKey('publish_parcel_size_${item.code}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _maxParcelSize = item.code),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: sel ? AppColors.navy : AppColors.slateBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: sel ? AppColors.navy : AppColors.slateBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.icon,
                              size: 15,
                              color: sel ? Colors.white : AppColors.navy,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              item.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    sel ? FontWeight.w700 : FontWeight.w600,
                                color: sel ? Colors.white : AppColors.navy,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (_maxParcelSize == 'other') ...[
                  const SizedBox(height: 10),
                  MashwarTextField(
                    key: const ValueKey('publish_custom_parcel_size_input'),
                    controller: _customParcelSizeController,
                    inputFormatters: [LengthLimitingTextInputFormatter(100)],
                    label: isAr
                        ? 'حدد نوع أو حجم الطرود المسموحة في سيارتك'
                        : 'Specify Custom Package Size Accepted',
                    hint: isAr
                        ? 'مثال: شنطة سفر كبيرة أو معدات طولها 1.5م'
                        : 'e.g. Large suitcase or 1.5m gear in trunk',
                  ),
                ],
                const SizedBox(height: 14),
                MashwarTextField(
                  controller: _parcelFeeController,
                  label: isAr
                      ? 'رسوم توصيل الطرد على طريقك (ر.س)'
                      : 'Parcel Delivery Fee Along Route (SAR)',
                  hint: '25',
                  keyboardType: TextInputType.number,
                  inputFormatters: [LengthLimitingTextInputFormatter(6)],
                  errorText: _parcelFeeError,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['15', '25', '40', '60'].map((fee) {
                    final sel = _parcelFeeController.text.trim() == fee;
                    return ActionChip(
                      label: Text('$fee ${isAr ? "ر.س" : "SAR"}'),
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w600,
                        color: sel ? Colors.white : AppColors.navy,
                        fontFamily: 'Cairo',
                      ),
                      backgroundColor: sel ? AppColors.navy : Colors.white,
                      side: BorderSide(
                        color: sel ? AppColors.navy : AppColors.slateBorder,
                      ),
                      onPressed: () => setState(() {
                        _parcelFeeController.text = fee;
                        _parcelFeeError = null;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  isAr ? 'سعة الأمتعة والطرود' : 'Cargo Weight Capacity',
                  style: AppTypography.label(color: AppColors.navy).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [15, 30, 40].map((kg) {
                    final sel = _cargoWeightKg == kg;
                    return MashwarChip(
                      key: ValueKey('publish_cargo_weight_$kg'),
                      label: isAr ? '$kg كجم' : '$kg kg',
                      isSelected: sel,
                      onTap: () => setState(() => _cargoWeightKg = kg),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatQarValue(double amount) {
    final rounded = (amount * 100).round();
    if (rounded % 100 == 0) {
      return (rounded ~/ 100).toString();
    }
    return amount.toStringAsFixed(1);
  }

  Widget _buildStep3PreferencesAndSummary(bool isAr) {
    final seatPrice = _priceController.text.trim();
    final parcelFee = _parcelFeeController.text.trim();
    final parsedSeatPrice = (double.tryParse(seatPrice) ?? 35.0).clamp(0.0, 10000.0);
    final parsedParcelFee = _acceptParcels
        ? (double.tryParse(parcelFee) ?? 25.0).clamp(0.0, 10000.0)
        : 0.0;
    final earningsPreview = TripStopPlanner.estimatePotentialEarnings(
      seatsCount: _seatsCount,
      pricePerSeatQar: parsedSeatPrice,
      acceptsParcels: _acceptParcels,
      parcelFeeQar: parsedParcelFee,
    );

    return Column(
      key: const ValueKey('publish_step_3'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'تفضيلات الحجز وملاحظات المسار' : 'Booking Preferences',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.goldSurface.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: AppColors.goldDark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'موافقة الكابتن مطلوبة لكل طلب'
                                : 'Driver approval required for every request',
                            style: AppTypography.body().copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAr
                                ? 'تصل طلبات المقاعد والطرود قيد الانتظار حتى توافق عليها يدوياً'
                                : 'All seat and parcel requests stay pending until you explicitly approve them',
                            style: AppTypography.bodySmall(
                              color: AppColors.textSecondary,
                            ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isAr ? 'أقصى انحراف مقبول' : 'Maximum Detour Tolerance',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [5, 10, 15, 20].map((mins) {
                  final sel = _maxDetourMinutes == mins;
                  return MashwarChip(
                    key: ValueKey('publish_detour_tolerance_$mins'),
                    label: isAr ? '+$mins د' : '+$mins min',
                    isSelected: sel,
                    onTap: () => setState(() => _maxDetourMinutes = mins),
                  );
                }).toList(),
              ),
              if (_findService(
                    _tryReadAdmin(context, listen: true),
                    'shared_seats',
                  )?.allowsLadiesOnly ??
                  true) ...[
                const Divider(height: 16, color: AppColors.slateBorder),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: AppColors.ladiesPink,
                  value: _ladiesOnly,
                  onChanged: (val) => setState(() => _ladiesOnly = val),
                  title: Text(
                    isAr ? 'مخصص للسيدات فقط' : 'Ladies Only',
                    style: AppTypography.body().copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: AppColors.navy,
                    ),
                  ),
                  subtitle: Text(
                    isAr
                        ? 'حصر حجز المقاعد على المسافرات الموثقات'
                        : 'Restrict passenger seat bookings to verified women',
                    style: AppTypography.bodySmall(
                      color: AppColors.textSecondary,
                    ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              MashwarTextField(
                controller: _notesController,
                inputFormatters: [LengthLimitingTextInputFormatter(500)],
                label: isAr
                    ? 'ملاحظات إضافية للركاب أو مرسلي الطرود (اختياري)'
                    : 'Trip & Parcel Notes (Optional)',
                hint: isAr
                    ? 'مثال: التحرك من محطة المترو، مساحة كافية لحقيبة متوسطة...'
                    : 'e.g. Pickup near metro gate, trunk space available...',
                maxLines: 2,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Live Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.sand,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.slateBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.fact_check_outlined,
                    color: AppColors.teal,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAr ? 'ملخص رحلتك الجاهزة للنشر' : 'Live Trip Summary',
                    style: AppTypography.title().copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSummaryRow(
                isAr ? 'المسار' : 'Route',
                '${context.trRoute("$_fromCity ← $_toCity")}${_stopover != null ? " (${context.trCity(_stopover!)})" : ""}',
              ),
              const Divider(height: 16, color: AppColors.slateBorder),
              _buildSummaryRow(
                isAr ? 'الموعد' : 'Schedule',
                '$_date ($_flexibility · ${isAr ? "انحراف +$_maxDetourMinutes د" : "+$_maxDetourMinutes min detour"})',
              ),
              const Divider(height: 16, color: AppColors.slateBorder),
              _buildSummaryRow(
                isAr ? 'المقاعد الشاغرة' : 'Empty Seats',
                isAr
                    ? '$_seatsCount مقاعد · $seatPrice ر.س للمقعد'
                    : '$_seatsCount seats · $seatPrice SAR / seat',
              ),
              const Divider(height: 16, color: AppColors.slateBorder),
              _buildSummaryRow(
                isAr ? 'الطرود على الطريق' : 'Route Parcels',
                _acceptParcels
                    ? (isAr
                        ? 'متاح (${_parcelSizeLabel(_maxParcelSize, isAr)} · $_cargoWeightKg كجم · $parcelFee ر.س)'
                        : 'Accepted (${_parcelSizeLabel(_maxParcelSize, isAr)} · $_cargoWeightKg kg · $parcelFee SAR)')
                    : (isAr ? 'مقاعد فقط' : 'Seats only'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Combined Trip Earnings Preview Card right above the Publish CTA
        Container(
          key: const ValueKey('publish_combined_earnings_preview'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.teal.withValues(alpha: 0.32),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: AppColors.teal,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'تقدير الأرباح المجمّعة للرحلة'
                              : 'Combined Trip Earnings Preview',
                          style: AppTypography.title().copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _acceptParcels
                              ? (isAr
                                  ? '$_seatsCount مقاعد × ${_formatQarValue(parsedSeatPrice)} ر.س + طرد مسار (${_formatQarValue(parsedParcelFee)} ر.س)'
                                  : '$_seatsCount seats × ${_formatQarValue(parsedSeatPrice)} SAR + 1 route parcel (${_formatQarValue(parsedParcelFee)} SAR)')
                              : (isAr
                                  ? '$_seatsCount مقاعد × ${_formatQarValue(parsedSeatPrice)} ر.س (بدون طرود)'
                                  : '$_seatsCount seats × ${_formatQarValue(parsedSeatPrice)} SAR (seats only)'),
                          style: AppTypography.bodySecondary().copyWith(
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'إجمالي العائد' : 'Gross Earnings',
                            style: AppTypography.label(
                              color: AppColors.textSecondary,
                            ).copyWith(fontSize: 11.5),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isAr
                                ? '${_formatQarValue(earningsPreview.grossEarningsQar)} ر.س'
                                : '${_formatQarValue(earningsPreview.grossEarningsQar)} SAR',
                            style: AppTypography.title(color: AppColors.navy)
                                .copyWith(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tealSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.teal.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'صافي ربحك المتوقع' : 'Net After Fees',
                            style: AppTypography.label(color: AppColors.teal)
                                .copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isAr
                                ? '${_formatQarValue(earningsPreview.netEarningsQar)} ر.س'
                                : '${_formatQarValue(earningsPreview.netEarningsQar)} SAR',
                            style: AppTypography.title(color: AppColors.teal)
                                .copyWith(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'بعد رسوم المنصة (${_acceptParcels ? "11% مقاعد · 18% طرود" : "11% مقاعد"} = ${_formatQarValue(earningsPreview.platformFeeQar)} ر.س)'
                    : 'After platform fees (${_acceptParcels ? "11% seats · 18% parcels" : "11% seats"} = ${_formatQarValue(earningsPreview.platformFeeQar)} SAR)',
                style: AppTypography.label(color: AppColors.textSecondary)
                    .copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPublishedView(BuildContext context, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: MashwarFadeSlideIn(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                    boxShadow: isDark
                        ? const []
                        : [
                            BoxShadow(
                              color: _saudiNavy.withValues(alpha: 0.05),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                          color: AppColors.emeraldSurface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.emerald,
                          size: 44,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        isAr ? 'تم نشر رحلتك بنجاح!' : 'Trip Published Live!',
                        style: AppTypography.largeTitle(color: titleColor)
                            .copyWith(fontSize: 22),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAr
                            ? 'رحلتك (${context.trRoute("$_fromCity ← $_toCity")}) متاحة الآن لحجز المقاعد${_acceptParcels ? " وإرسال الطرود على طريقك" : ""}.'
                            : 'Your trip (${context.trRoute("$_fromCity ← $_toCity")}) is now visible for seat bookings${_acceptParcels ? " and route parcels" : ""}.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary(),
                      ),
                      const SizedBox(height: 24),
                      MashwarButton(
                        text: isAr ? 'مشاركة رابط الرحلة' : 'Share Trip Link',
                        variant: MashwarButtonVariant.secondary,
                        icon: const Icon(
                          Icons.share_outlined,
                          color: AppColors.navy,
                          size: 18,
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'تم نسخ رابط الرحلة للمشاركة'
                                    : 'Trip link copied to clipboard',
                              ),
                              backgroundColor: AppColors.emerald,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      MashwarButton(
                        text: isAr ? 'العودة للرحلات والطرود' : 'Done',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCityTapTile({
    required Color dotColor,
    required String label,
    required String city,
    required VoidCallback onTap,
    bool isSquare = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: dotColor,
                shape: isSquare ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: isSquare ? BorderRadius.circular(3) : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTypography.label(color: AppColors.textSecondary)
                        .copyWith(fontSize: 10.5),
                  ),
                  Text(
                    city,
                    style: AppTypography.body().copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.bodySecondary()),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }
}
