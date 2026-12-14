import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_text_field.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/parcel_model.dart';
import '../../data/models/ride_model.dart';
import '../../state/admin_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../home/city_search_modal.dart';
import 'parcel_tracking_screen.dart';
import 'prohibited_items_sheet.dart';

class SendParcelScreen extends StatefulWidget {
  const SendParcelScreen({
    super.key,
    this.ride, // OPTIONAL! When null, user selects route/traveler or posts standalone parcel request
    this.initialFromCity,
    this.initialToCity,
  });

  final RideModel? ride;
  final String? initialFromCity;
  final String? initialToCity;

  @override
  State<SendParcelScreen> createState() => _SendParcelScreenState();
}

class _SendParcelScreenState extends State<SendParcelScreen> {
  int _currentStep = 1; // 1..3
  double _swapTurns = 0.0;

  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213754);

  // Step 1: Route & Traveler Selection
  late String _fromCity;
  late String _toCity;
  RideModel? _selectedRide;
  late final TextEditingController _proposedFeeController;
  String? _step1Error;

  static bool get _isLiveMode =>
      AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

  // Step 2: Parcel Details
  ParcelSize _selectedSize = ParcelSize.small;
  bool _isCustomSize = false;
  final TextEditingController _customSizeController = TextEditingController();
  final TextEditingController _descController = TextEditingController(
    text: _isLiveMode ? '' : 'أوراق ومستندات مغلفة',
  );
  final TextEditingController _weightController = TextEditingController(
    text: _isLiveMode ? '' : '2.0',
  );
  final TextEditingController _valController = TextEditingController(
    text: _isLiveMode ? '' : '250',
  );
  String? _customSizeError;
  String? _descError;
  String? _weightError;
  String? _valueError;

  // Step 3: Recipient & OTP Security
  final TextEditingController _receiverNameController = TextEditingController(
    text: _isLiveMode ? '' : 'نورة القحطاني',
  );
  final TextEditingController _receiverPhoneController = TextEditingController(
    text: _isLiveMode ? '' : '+966 551234567',
  );
  bool _agreedProhibited = false;
  bool _isSubmitting = false;
  String? _receiverNameError;
  String? _receiverPhoneError;

  @override
  void initState() {
    super.initState();
    _selectedRide = widget.ride;
    _fromCity = widget.ride?.fromCity ??
        (widget.initialFromCity?.trim().isNotEmpty == true
            ? widget.initialFromCity!.trim()
            : 'الرياض');
    _toCity = widget.ride?.toCity ??
        (widget.initialToCity?.trim().isNotEmpty == true
            ? widget.initialToCity!.trim()
            : 'جدة');
    _proposedFeeController = TextEditingController(
      text: '${widget.ride?.parcelPrice ?? 25}',
    );
  }

  @override
  void dispose() {
    _proposedFeeController.dispose();
    _customSizeController.dispose();
    _descController.dispose();
    _weightController.dispose();
    _valController.dispose();
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    super.dispose();
  }

  static String? _validateInternationalPhone(String raw, bool isAr) {
    final compact = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '').trim();
    if (compact.isEmpty) {
      return isAr ? 'يرجى إدخال رقم هاتف المستلم' : 'Enter recipient phone';
    }
    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(compact)) {
      return isAr
          ? 'أدخل رقماً دولياً صحيحاً (8 إلى 15 رقماً، ويقبل الرمز +)'
          : 'Enter a valid phone number (8–15 digits, optional +)';
    }
    return null;
  }

  Future<void> _pickCity({required bool isFrom, required bool isAr}) async {
    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CitySearchModal(
          title: isFrom
              ? (isAr ? 'مدينة استلام الطرد' : 'Parcel Pickup City')
              : (isAr ? 'مدينة تسليم الطرد' : 'Parcel Dropoff City'),
          initialValue: isFrom ? _fromCity : _toCity,
        ),
      ),
    );
    if (picked != null && picked.trim().isNotEmpty && mounted) {
      setState(() {
        if (isFrom) {
          _fromCity = picked.trim();
        } else {
          _toCity = picked.trim();
        }
        if (widget.ride == null) {
          _selectedRide = null;
        }
        _step1Error = null;
      });
    }
  }

  void _swapCities() {
    if (widget.ride != null) return;
    setState(() {
      _swapTurns += 0.5;
      final tmp = _fromCity;
      _fromCity = _toCity;
      _toCity = tmp;
      _selectedRide = null;
      _step1Error = null;
    });
  }

  bool _validateStep1(bool isAr) {
    final effFrom = (_selectedRide?.fromCity ?? _fromCity).trim();
    final effTo = (_selectedRide?.toCity ?? _toCity).trim();
    if (effFrom.isEmpty || effTo.isEmpty || effFrom == effTo) {
      setState(() {
        _step1Error = isAr
            ? 'يرجى اختيار نقطة استلام ووجهة مختلفتين للمسار'
            : 'Please choose distinct pickup and destination cities';
      });
      return false;
    }
    if (_selectedRide == null) {
      final fee = int.tryParse(_proposedFeeController.text.trim());
      if (fee == null || fee < 5 || fee > 5000) {
        setState(() {
          _step1Error = isAr
              ? 'يرجى تحديد رسوم توصيل مقترحة بين 5 و 5000'
              : 'Enter a proposed delivery fee between 5 and 5000';
        });
        return false;
      }
    }
    setState(() => _step1Error = null);
    return true;
  }

  bool _validateStep2(bool isAr) {
    final desc = _descController.text.trim();
    final customSize = _customSizeController.text.trim();
    final weight = double.tryParse(_weightController.text.trim()) ?? 0.0;
    final value = int.tryParse(_valController.text.trim()) ?? 0;

    // Enforce live Admin thresholds (gracefully falling back to defaults when
    // AdminProvider is absent in isolated widget tests).
    double maxWeightKg = 25.0;
    int maxDeclaredValue = 50000;
    try {
      final admin = Provider.of<AdminProvider?>(context, listen: false);
      if (admin != null) {
        for (final s in admin.settingsList) {
          if (s.key == 'parcel_max_weight_kg') {
            final parsed = double.tryParse(s.value.trim());
            if (parsed != null && parsed >= 0.5) maxWeightKg = parsed;
          } else if (s.key == 'parcel_max_declared_value') {
            final parsed = int.tryParse(s.value.trim());
            if (parsed != null && parsed >= 50) maxDeclaredValue = parsed;
          }
        }
      }
    } catch (_) {}

    final maxWeightDisplay = maxWeightKg == maxWeightKg.roundToDouble()
        ? maxWeightKg.toInt().toString()
        : maxWeightKg.toStringAsFixed(1);

    setState(() {
      _customSizeError = _isCustomSize && customSize.length < 2
          ? (isAr
              ? 'يرجى توضيح الحجم أو الأبعاد المخصصة للطرد'
              : 'Please specify the custom package dimensions or type')
          : null;
      _descError = desc.isEmpty
          ? (isAr
              ? 'يرجى كتابة وصف الطرد أو الغرض'
              : 'Please describe the parcel contents')
          : null;
      _weightError = (weight < 0.1 || weight > maxWeightKg)
          ? (isAr
              ? 'الوزن المسموح بين 0.1 و $maxWeightDisplay كجم'
              : 'Allowed weight is 0.1 to $maxWeightDisplay kg')
          : null;
      _valueError = (value <= 0 || value > maxDeclaredValue)
          ? (isAr
              ? 'أدخل قيمة تقديرية صحيحة (1 - $maxDeclaredValue)'
              : 'Enter a valid declared value (1 - $maxDeclaredValue)')
          : null;
    });

    return _customSizeError == null &&
        _descError == null &&
        _weightError == null &&
        _valueError == null;
  }

  Future<void> _handleNextOrSubmit(bool isAr) async {
    if (_isSubmitting) return;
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

    // Step 3 Validation & Final Submission
    if (!_validateStep1(isAr)) {
      setState(() => _currentStep = 1);
      return;
    }
    if (!_validateStep2(isAr)) {
      setState(() => _currentStep = 2);
      return;
    }

    final receiverName = _receiverNameController.text.trim();
    final receiverPhone = _receiverPhoneController.text.trim();
    final phoneErr = _validateInternationalPhone(receiverPhone, isAr);

    setState(() {
      _receiverNameError = receiverName.length < 2
          ? (isAr ? 'يرجى إدخال اسم المستلم كاملاً' : 'Enter recipient name')
          : null;
      _receiverPhoneError = phoneErr;
    });

    if (_receiverNameError != null || _receiverPhoneError != null) {
      return;
    }

    if (!_agreedProhibited) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى التأكيد على خلو الطرد من المواد المحظورة'
                : 'Please confirm no prohibited items are included',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final effFrom = (_selectedRide?.fromCity ?? _fromCity).trim();
    final effTo = (_selectedRide?.toCity ?? _toCity).trim();
    final rawDesc = _descController.text.trim();
    final customSizeText = _customSizeController.text.trim();
    final desc = _isCustomSize && customSizeText.isNotEmpty
        ? (isAr
            ? '[$customSizeText] $rawDesc'
            : '[Custom: $customSizeText] $rawDesc')
        : rawDesc;
    final weight = double.tryParse(_weightController.text.trim()) ?? 1.0;
    final value = int.tryParse(_valController.text.trim()) ?? 100;
    final resolvedFee = _selectedRide != null
        ? _selectedRide!.parcelPrice
        : (int.tryParse(_proposedFeeController.text.trim()) ?? 25);

    final parcels = context.read<ParcelsProvider>();
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final board = Provider.of<BoardProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final nav = Navigator.of(context);

    final parcelExpiresAt = _selectedRide?.departureAt ??
        DateTime.now().add(const Duration(hours: 48));

    setState(() => _isSubmitting = true);
    final createdParcel = await parcels.sendParcelAsync(
      ride: _selectedRide,
      rideId: _selectedRide?.id,
      expiresAt: parcelExpiresAt,
      driverName: _selectedRide?.driverName ?? '',
      driverId: _selectedRide?.driverId,
      fromCity: effFrom,
      toCity: effTo,
      route: _selectedRide != null
          ? '$effFrom ← $effTo · ${_selectedRide!.departureTime}'
          : '$effFrom ← $effTo',
      description: desc,
      size: _selectedSize,
      weightKg: weight,
      estimatedValue: value,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      senderId: auth?.user.id,
      senderName: auth?.user.fullName,
      senderPhone: auth?.user.phone,
      fee: resolvedFee,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (createdParcel == null) {
      final errDetail = parcels.lastError?.trim();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            errDetail != null && errDetail.isNotEmpty
                ? (isAr
                    ? 'تعذّر إنشاء طلب الطرد: $errDetail'
                    : 'Failed to create parcel request: $errDetail')
                : (isAr
                    ? 'تعذّر إنشاء طلب الطرد. حاول مرة أخرى.'
                    : 'Failed to create parcel request. Please try again.'),
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // If posted as an open standalone route parcel request, mirror to BoardProvider
    // so travelers heading to that destination see it immediately!
    if (_selectedRide == null) {
      board?.postAd(
        type: BoardAdType.parcelRequest,
        fromCity: effFrom,
        toCity: effTo,
        timeText: isAr
            ? 'أقرب مسافر متاح · ${weight.toStringAsFixed(1)} كجم'
            : 'Next traveler · ${weight.toStringAsFixed(1)} kg',
        description: isAr
            ? 'طرد على الطريق ($desc) · تسليم محمي بكود OTP'
            : 'Route parcel ($desc) · OTP-verified handover',
        priceOrBudget: resolvedFee,
        maxParcelSize: _selectedSize.name,
        serviceSubTagAr: 'طرد على الطريق',
        serviceSubTagEn: 'Route Parcel',
        linkedParcelId: createdParcel.id,
        isVerified: auth?.user.isVerified ?? false,
        expiresAt: parcelExpiresAt,
      );
    }

    nav.pushReplacement(
      MaterialPageRoute(
        builder: (_) => ParcelTrackingScreen(parcel: createdParcel),
      ),
    );
  }

  List<RideModel> _matchingTravelers(BuildContext context) {
    final ridesProvider = Provider.of<RidesProvider?>(context);
    if (ridesProvider == null) return const [];
    final currentUid =
        Provider.of<AuthProvider?>(context)?.user.id.trim() ?? '';
    final now = DateTime.now();
    final f = _fromCity.trim().toLowerCase();
    final t = _toCity.trim().toLowerCase();

    return ridesProvider.allRides.where((r) {
      if (!r.acceptsParcels ||
          r.status != 'active' ||
          r.isExpiredAt(now) ||
          (currentUid.isNotEmpty && r.driverId?.trim() == currentUid)) {
        return false;
      }
      final matchFrom = f.isEmpty ||
          r.fromCity.toLowerCase().contains(f) ||
          (r.stopoverCity?.toLowerCase().contains(f) ?? false);
      final matchTo = t.isEmpty ||
          r.toCity.toLowerCase().contains(t) ||
          (r.stopoverCity?.toLowerCase().contains(t) ?? false);
      return matchFrom && matchTo;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    final stepTitles = isAr
        ? [
            '1. المسار والمسافر',
            '2. تفاصيل الطرد أو الغرض',
            '3. بيانات المستلم وكود الأمان OTP',
          ]
        : [
            '1. Route & Traveler',
            '2. Parcel Details',
            '3. Recipient & OTP Security',
          ];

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
              pillar: MashwarServicePillar.routeParcels,
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isAr ? 'أرسل طرداً على الطريق' : 'Send Parcel on Route',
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
            constraints: const BoxConstraints(maxWidth: 760),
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
                      child: _buildCurrentStepContent(context, isAr),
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
                              ? const ValueKey('send_parcel_submit_btn')
                              : ValueKey('send_parcel_next_$_currentStep'),
                          text: _currentStep == 3
                              ? (isAr
                                  ? 'إرسال طلب الطرد'
                                  : 'Send Parcel Request')
                              : (isAr ? 'التالي' : 'Next Step'),
                          isLoading: _isSubmitting,
                          onPressed: () => _handleNextOrSubmit(isAr),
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

  Widget _buildCurrentStepContent(BuildContext context, bool isAr) {
    switch (_currentStep) {
      case 1:
        return _buildStep1RouteAndTraveler(context, isAr);
      case 2:
        return _buildStep2ParcelDetails(isAr);
      case 3:
      default:
        return _buildStep3RecipientAndOtp(context, isAr);
    }
  }

  Widget _buildStep1RouteAndTraveler(BuildContext context, bool isAr) {
    final matchingRides =
        widget.ride != null ? <RideModel>[] : _matchingTravelers(context);

    return Column(
      key: const ValueKey('parcel_step_1'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_step1Error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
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
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Pre-selected Traveler Card (when navigated from a specific trip)
        if (_selectedRide != null) ...[
          MashwarSectionCard(
            borderRadius: 16,
            borderColor: AppColors.slateBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const MashwarServicePillarIcon(
                      pillar: MashwarServicePillar.routeParcels,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'شحن مباشر مع المسافر ${_selectedRide!.driverName}'
                                : 'Direct Delivery with ${_selectedRide!.driverName}',
                            style: AppTypography.title().copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${_selectedRide!.driverCar} · ★ ${_selectedRide!.driverRating}',
                            style: AppTypography.bodySmall(
                              color: AppColors.textSecondary,
                            ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cobaltSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Text(
                        '${_selectedRide!.parcelPrice} ${isAr ? "ر.س" : "SAR"}',
                        style: AppTypography.title(color: AppColors.navy)
                            .copyWith(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.sand,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: MashwarRouteTimeline(
                    from:
                        '${context.trCity(_selectedRide!.fromCity)} · ${_selectedRide!.pickupPoint}',
                    to: '${context.trCity(_selectedRide!.toCity)} · ${_selectedRide!.dropoffPoint}',
                    trailingTop: _selectedRide!.departureTime,
                    compact: true,
                  ),
                ),
                if (widget.ride == null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _selectedRide = null),
                      icon: const Icon(
                        Icons.swap_calls_rounded,
                        size: 16,
                        color: AppColors.navy,
                      ),
                      label: Text(
                        isAr
                            ? 'تغيير المسافر أو إرسال كطلب مفتوح'
                            : 'Change Traveler or Send Open Request',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                          fontSize: 12.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ] else ...[
          // Route Picker Card when no ride was pre-passed
          MashwarSectionCard(
            borderRadius: 16,
            borderColor: AppColors.slateBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'حدّد مسار الطرد' : 'Select Parcel Route',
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
                            _RouteSelectorRow(
                              dotColor: AppColors.teal,
                              label: isAr ? 'من (نقطة الاستلام)' : 'Pickup City',
                              value: context.trCity(_fromCity),
                              onTap: () =>
                                  _pickCity(isFrom: true, isAr: isAr),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Divider(
                                height: 1,
                                color: AppColors.slateBorder,
                              ),
                            ),
                            _RouteSelectorRow(
                              dotColor: AppColors.navy,
                              isSquare: true,
                              label: isAr ? 'إلى (نقطة التسليم)' : 'Dropoff City',
                              value: context.trCity(_toCity),
                              onTap: () =>
                                  _pickCity(isFrom: false, isAr: isAr),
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
                const SizedBox(height: 14),
                MashwarTextField(
                  controller: _proposedFeeController,
                  label: isAr
                      ? 'مكافأة التوصيل المقترحة للمسافر (ر.س)'
                      : 'Proposed Delivery Fee for Traveler (SAR)',
                  hint: '25',
                  keyboardType: TextInputType.number,
                  inputFormatters: [LengthLimitingTextInputFormatter(6)],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Open Route Request Option + Available Parcel-Friendly Travelers
          Text(
            isAr
                ? 'المسافرون المتاحون على هذا الطريق (${matchingRides.length})'
                : 'Parcel-Friendly Travelers on Route (${matchingRides.length})',
            style: AppTypography.title().copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          MashwarHoverCard(
            borderRadius: BorderRadius.circular(16),
            backgroundColor: AppColors.cobaltSurface,
            borderColor: AppColors.navy.withValues(alpha: 0.3),
            hoverBorderColor: AppColors.navy,
            padding: const EdgeInsets.all(14),
            onTap: () => setState(() => _selectedRide = null),
            child: Row(
              children: [
                const Icon(
                  Icons.radar_rounded,
                  color: AppColors.navy,
                  size: 21,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'نشر كطلب مفتوح للمسافرين في هذا الاتجاه'
                            : 'Post as Open Route Request',
                        style: AppTypography.body().copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        isAr
                            ? 'يظهر لكل مسافر متجه إلى ${context.trCity(_toCity)} ليستلم الطرد في طريقه'
                            : 'Visible to any verified traveler heading to ${context.trCity(_toCity)}',
                        style: AppTypography.bodySmall(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.navy,
                  size: 20,
                ),
              ],
            ),
          ),
          if (matchingRides.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final traveler in matchingRides.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MashwarHoverCard(
                  borderRadius: BorderRadius.circular(16),
                  borderColor: AppColors.slateBorder,
                  hoverBorderColor: AppColors.navy,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    setState(() {
                      _selectedRide = traveler;
                      _fromCity = traveler.fromCity;
                      _toCity = traveler.toCity;
                      _step1Error = null;
                    });
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: AppColors.cobaltSurface,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          traveler.driverName.isNotEmpty
                              ? traveler.driverName[0]
                              : 'T',
                          style: AppTypography.title(color: AppColors.navy)
                              .copyWith(fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              traveler.driverName,
                              style: AppTypography.body().copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              '${context.trRoute("${traveler.fromCity} ← ${traveler.toCity}")} · ${traveler.departureTime}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cobaltSurface,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: AppColors.slateBorder),
                        ),
                        child: Text(
                          isAr
                              ? 'اختر (${traveler.parcelPrice} ر.س)'
                              : 'Select (${traveler.parcelPrice} SAR)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _buildStep2ParcelDetails(bool isAr) {
    final sizeOptions = <({
      ParcelSize size,
      String title,
      String hint,
      IconData icon,
    })>[
      (
        size: ParcelSize.envelope,
        title: isAr ? 'ظرف مستندات' : 'Envelope',
        hint: isAr ? 'أوراق، مفاتيح (حتى 0.5 كجم)' : 'Docs, keys (up to 0.5 kg)',
        icon: Icons.mail_outline_rounded,
      ),
      (
        size: ParcelSize.small,
        title: isAr ? 'حقيبة صغيرة' : 'Small Bag',
        hint: isAr ? 'علبة، ملابس (1 - 5 كجم)' : 'Small bag (1 - 5 kg)',
        icon: Icons.shopping_bag_outlined,
      ),
      (
        size: ParcelSize.medium,
        title: isAr ? 'صندوق متوسط' : 'Medium Box',
        hint: isAr ? 'كرتون متوسط (5 - 12 كجم)' : 'Carton (5 - 12 kg)',
        icon: Icons.inventory_2_outlined,
      ),
      (
        size: ParcelSize.large,
        title: isAr ? 'طرد كبير' : 'Large Parcel',
        hint: isAr ? 'شنطة سفر بالصندوق (حتى 25 كجم)' : 'Trunk item (up to 25 kg)',
        icon: Icons.luggage_outlined,
      ),
    ];

    final quickContents = isAr
        ? [
            'أوراق ومستندات مغلفة',
            'ملابس وأغراض شخصية',
            'جهاز إلكتروني مبطن',
            'قطع غيار أو مستلزمات',
          ]
        : [
            'Sealed official documents',
            'Personal clothes & bag',
            'Packaged electronics',
            'Light spare parts',
          ];

    return Column(
      key: const ValueKey('parcel_step_2'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'اختر حجم الطرد أو الغرض' : 'Select Package Size',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final halfW = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ...sizeOptions.map((opt) {
                        final isSel = !_isCustomSize && _selectedSize == opt.size;
                        return SizedBox(
                          width: halfW,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _isCustomSize = false;
                              _selectedSize = opt.size;
                              _customSizeError = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? AppColors.cobaltSurface
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSel
                                      ? AppColors.navy
                                      : AppColors.slateBorder,
                                  width: isSel ? 1.4 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Icon(
                                        opt.icon,
                                        size: 19,
                                        color: AppColors.navy,
                                      ),
                                      if (isSel)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 16,
                                          color: AppColors.navy,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    opt.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body().copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                  Text(
                                    opt.hint,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodySmall(
                                      color: AppColors.textSecondary,
                                    ).copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      SizedBox(
                        width: constraints.maxWidth,
                        child: InkWell(
                          key: const ValueKey('parcel_size_other'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() {
                            _isCustomSize = true;
                            _selectedSize = ParcelSize.large;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: _isCustomSize
                                  ? AppColors.cobaltSurface
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _isCustomSize
                                    ? AppColors.navy
                                    : AppColors.slateBorder,
                                width: _isCustomSize ? 1.4 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.tune_rounded,
                                  size: 19,
                                  color: AppColors.navy,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAr
                                            ? 'أخرى (مقاس أو شكل مخصص)'
                                            : 'Other (Custom Size / Shape)',
                                        style: AppTypography.body().copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: AppColors.navy,
                                        ),
                                      ),
                                      Text(
                                        isAr
                                            ? 'مثل: أنبوب طويل، لوحة فنية، طرد بتغليف خاص...'
                                            : 'e.g. Long tube, framed item, special packaging...',
                                        style: AppTypography.bodySmall(
                                          color: AppColors.textSecondary,
                                        ).copyWith(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_isCustomSize)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: AppColors.navy,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (_isCustomSize) ...[
                const SizedBox(height: 12),
                MashwarTextField(
                  key: const ValueKey('parcel_custom_size_input'),
                  controller: _customSizeController,
                  inputFormatters: [LengthLimitingTextInputFormatter(100)],
                  label: isAr
                      ? 'حدد الأبعاد أو طبيعة التغليف *'
                      : 'Specify Custom Dimensions / Type *',
                  hint: isAr
                      ? 'مثال: صندوق 60×40 سم أو أنبوب طول 1 متر'
                      : 'e.g. 60x40cm box or 1m rolled tube',
                  errorText: _customSizeError,
                ),
              ],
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
                isAr ? 'وصف المحتوى والوزن' : 'Contents & Weight',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...quickContents.map((preset) {
                    final sel = _descController.text.trim() == preset;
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
                      onPressed: () => setState(() {
                        _descController.text = preset;
                        _descError = null;
                      }),
                    );
                  }),
                  ActionChip(
                    key: const ValueKey('parcel_content_other'),
                    avatar: const Icon(
                      Icons.edit_outlined,
                      size: 14,
                      color: AppColors.navy,
                    ),
                    label: Text(isAr ? 'أخرى (وصف مخصص)' : 'Other (Custom)'),
                    labelStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      fontFamily: 'Cairo',
                    ),
                    backgroundColor: AppColors.cobaltSurface,
                    side: const BorderSide(color: AppColors.slateBorder),
                    onPressed: () => setState(() {
                      _descController.clear();
                      _descError = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MashwarTextField(
                controller: _descController,
                inputFormatters: [LengthLimitingTextInputFormatter(300)],
                label: isAr ? 'وصف الطرد أو الغرض' : 'Parcel Description',
                hint: isAr
                    ? 'مثال: ظرف مستندات، حقيبة شخصية...'
                    : 'e.g. Sealed documents, small bag...',
                errorText: _descError,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: MashwarTextField(
                      controller: _weightController,
                      label: isAr ? 'الوزن (0.1 - 25 كجم)' : 'Weight (0.1 - 25 kg)',
                      hint: '2.0',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      errorText: _weightError,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MashwarTextField(
                      controller: _valController,
                      label:
                          isAr ? 'القيمة المصرّح بها (ر.س)' : 'Declared Value (SAR)',
                      hint: '250',
                      keyboardType: TextInputType.number,
                      inputFormatters: [LengthLimitingTextInputFormatter(7)],
                      errorText: _valueError,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3RecipientAndOtp(BuildContext context, bool isAr) {
    final effFrom = (_selectedRide?.fromCity ?? _fromCity).trim();
    final effTo = (_selectedRide?.toCity ?? _toCity).trim();
    final resolvedFee = _selectedRide != null
        ? _selectedRide!.parcelPrice
        : (int.tryParse(_proposedFeeController.text.trim()) ?? 25);

    return Column(
      key: const ValueKey('parcel_step_3'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MashwarSectionCard(
          borderRadius: 20,
          borderColor: _saudiBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'بيانات مستلم الطرد' : 'Recipient Information',
                style: AppTypography.title().copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              MashwarTextField(
                controller: _receiverNameController,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                label: isAr ? 'اسم المستلم بالكامل' : 'Recipient Full Name',
                hint: isAr ? 'الاسم الثنائي أو الثلاثي' : 'Full Name',
                errorText: _receiverNameError,
              ),
              const SizedBox(height: 12),
              MashwarTextField(
                controller: _receiverPhoneController,
                inputFormatters: [LengthLimitingTextInputFormatter(20)],
                label: isAr
                    ? 'رقم جوال المستلم (يقبل الأرقام الدولية +)'
                    : 'Recipient Phone (International + supported)',
                hint: '+966 551234567',
                keyboardType: TextInputType.phone,
                errorText: _receiverPhoneError,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Dual OTP Security Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.tealSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.teal.withValues(alpha: 0.32),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: AppColors.teal,
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'تأمين مزدوج بكود الاستلام والتسليم (OTP)'
                          : 'Dual-OTP Handover Protection',
                      style: AppTypography.body().copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'تتفعّل أكواد الأمان للاستلام والتسليم (OTP) تلقائياً فور موافقة المسافر على طلب الطرد.'
                          : 'Pickup & Delivery OTP handover codes unlock automatically once the carrier approves your parcel request.',
                      style: AppTypography.bodySmall(
                        color: AppColors.textSecondary,
                      ).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Safety Terms Confirmation
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.slateBorder),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          color: AppColors.navy,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isAr
                                ? 'إقرار سلامة محتويات الطرد'
                                : 'Parcel Safety Declaration',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body().copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final agreed = await showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const ProhibitedItemsSheet(),
                      );
                      if (agreed == true && mounted) {
                        setState(() => _agreedProhibited = true);
                      }
                    },
                    child: Text(
                      isAr ? 'قائمة الممنوعات' : 'Prohibited Items',
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Checkbox(
                    key: const ValueKey('send_parcel_prohibited_checkbox'),
                    value: _agreedProhibited,
                    activeColor: AppColors.teal,
                    onChanged: (val) =>
                        setState(() => _agreedProhibited = val ?? false),
                  ),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'أقر بأن الطرد مكشوف للمسافر عند الاستلام ولا يحتوي على مواد ممنوعة أو خطرة'
                          : 'I confirm the parcel contains no prohibited or hazardous items',
                      style: AppTypography.bodySmall(
                        color: AppColors.textSecondary,
                      ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Live Shipment Summary Strip
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? _saudiSurfaceDark
                : _saudiSurfaceLight,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? _saudiBorderDark
                  : _saudiBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.trRoute('$effFrom ← $effTo'),
                      style: AppTypography.body(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : _saudiNavy,
                      ).copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      _selectedRide != null
                          ? (isAr
                              ? 'مع المسافر: ${_selectedRide!.driverName}'
                              : 'Traveler: ${_selectedRide!.driverName}')
                          : (isAr
                              ? 'طلب طرد مفتوح على المسار'
                              : 'Open Route Parcel Request'),
                      style: AppTypography.bodySmall(
                        color: AppColors.textSecondary,
                      ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _saudiGold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _saudiGold.withValues(alpha: 0.4)),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$resolvedFee ${isAr ? "ر.س" : "SAR"}',
                    style: AppTypography.title(color: _saudiNavy)
                        .copyWith(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RouteSelectorRow extends StatelessWidget {
  const _RouteSelectorRow({
    required this.dotColor,
    required this.label,
    required this.value,
    required this.onTap,
    this.isSquare = false,
  });

  final Color dotColor;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool isSquare;

  @override
  Widget build(BuildContext context) {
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
                    value,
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
}
