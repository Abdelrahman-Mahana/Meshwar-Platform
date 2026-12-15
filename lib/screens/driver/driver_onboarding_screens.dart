import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_chip.dart';
import '../../data/models/user_model.dart';
import '../../data/services/media_upload_service.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../auth/id_verification_screen.dart';
import '../safety/safety_screens.dart';
import 'publish_ride_screen.dart';

const Color _saudiCanvasLight = Color(0xFFF4F7FB);
const Color _saudiCanvasDark = Color(0xFF0A1626);
const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
const Color _saudiSurfaceDark = Color(0xFF13263E);
const Color _saudiNavy = Color(0xFF0A2240);
const Color _saudiBorder = Color(0xFFDCE4EE);
const Color _saudiBorderDark = Color(0xFF213754);

PreferredSizeWidget _buildDriverExecutiveAppBar(
  BuildContext context, {
  String? title,
  IconData leadingIcon = Icons.arrow_back_ios_new_rounded,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
  final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
  final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
  final titleColor = isDark ? Colors.white : _saudiNavy;
  return AppBar(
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
            leadingIcon,
            color: titleColor,
            size: 17,
          ),
        ),
        onPressed: () => Navigator.of(context).pop(),
      ),
    ),
    title: title == null
        ? null
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              title,
              style: AppTypography.title(color: titleColor).copyWith(
                fontSize: 18.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
  );
}

// Page 37: اربح من مقاعدك الشاغرة (Driver Onboarding Landing)
class DriverOnboardingScreen extends StatelessWidget {
  const DriverOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? _saudiCanvasDark : _saudiCanvasLight,
      appBar: _buildDriverExecutiveAppBar(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppDimens.space16,
                      ),
                      child: MashwarFadeSlideIn(
                        duration: const Duration(milliseconds: 260),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Stack(
                                children: [
                                  MashwarAssetArt(
                                    assetPath:
                                        'assets/images/hero_qatar_services.jpg',
                                    width: double.infinity,
                                    height: 165,
                                    borderRadius: BorderRadius.circular(18),
                                    fallbackIcon: Icons.handshake_rounded,
                                    fallbackBg: AppColors.cobaltSurface,
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            AppColors.navy
                                                .withValues(alpha: 0.55),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppDimens.space20),

                            Text(
                              isAr
                                  ? 'اربح من طريقك ومقاعدك وخدماتك اليومية'
                                  : 'Earn from routes, errands & empty seats',
                              textAlign: TextAlign.center,
                              style: AppTypography.largeTitle(),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isAr
                                  ? 'نفّذ طلبات الشراء بالفاتورة، توريد مواقع العمل، توصيل الطرود أو شارك مقاعدك بتسوية مباشرة وموثّقة بـ OTP.'
                                  : 'Fulfill shopping errands, worksite supplies, daily commutes or empty seats with direct OTP-verified settlement.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySecondary(),
                            ),
                            const SizedBox(height: AppDimens.space20),

                            Container(
                              padding: const EdgeInsets.all(AppDimens.space20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(
                                  AppDimens.radiusCard,
                                ),
                                border: Border.all(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              child: Column(
                                children: [
                                  _buildStepRow(
                                    '1',
                                    isAr
                                        ? 'وثّق هويتك الوطنية / الإقامة National ID ورخصتك'
                                        : 'Verify National ID / Iqama & Driver License',
                                  ),
                                  const Divider(
                                    height: 24,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepRow(
                                    '2',
                                    isAr
                                        ? 'فعّل استقبال الطلبات أو انشر خط سيرك'
                                        : 'Accept service requests or post your route',
                                  ),
                                  const Divider(
                                    height: 24,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepRow(
                                    '3',
                                    isAr
                                        ? 'نفّذ الخدمة واستلم أتعابك مباشرة فور مطابقة كود OTP'
                                        : 'Fulfill safely & settle directly upon OTP confirmation',
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 12),
                            Text(
                              isAr
                                  ? 'تستغرق المراجعة حتى 24 ساعة.'
                                  : 'Verification review takes up to 24 hours.',
                              textAlign: TextAlign.center,
                              style: AppTypography.label(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimens.space12),

                  MashwarButton(
                    key: const ValueKey('driver_onboarding_start_btn'),
                    text: isAr ? 'ابدأ التوثيق' : 'Start Verification',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DriverVerificationStepsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      isAr ? 'ليس الآن' : 'Not now',
                      style: AppTypography.bodySecondary(color: AppColors.navy),
                    ),
                  ),
                  const SizedBox(height: AppDimens.space12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepRow(String number, String text) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: AppColors.cobaltSurface,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: AppTypography.label(color: AppColors.navy)
                  .copyWith(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body().copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

// Page 38: قائمة الخطوات: توثيق السائق (Driver Verification 5 Steps)
class DriverVerificationStepsScreen extends StatefulWidget {
  const DriverVerificationStepsScreen({super.key});

  @override
  State<DriverVerificationStepsScreen> createState() =>
      _DriverVerificationStepsScreenState();
}

class _DriverVerificationStepsScreenState
    extends State<DriverVerificationStepsScreen> {
  String? _licenseFrontUrl;
  String? _licenseBackUrl;
  String? _carFrontUrl;
  String _carModel = '';
  String _carPlate = '';
  bool _isUploadingDoc = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hydrateVehicleDetails();
    });
  }

  Future<void> _hydrateVehicleDetails() async {
    if (!mounted) return;
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    String model = '';
    String plate = '';

    final tripVibe = auth?.user.tripVibe?.trim() ?? '';
    if (tripVibe.isNotEmpty) {
      final parts = tripVibe.split('·').map((e) => e.trim()).toList();
      if (parts.isNotEmpty && parts[0].isNotEmpty) {
        model = parts[0];
      }
      if (parts.length >= 3 && parts[2].isNotEmpty) {
        plate = parts[2];
      }
    }

    if (model.isEmpty || plate.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance()
            .timeout(const Duration(milliseconds: 200));
        final savedModel = prefs.getString('mashwar_vehicle_model')?.trim() ?? '';
        final savedLetters =
            prefs.getString('mashwar_vehicle_plate_letters')?.trim() ?? '';
        final savedNumbers =
            prefs.getString('mashwar_vehicle_plate_numbers')?.trim() ?? '';
        if (model.isEmpty && savedModel.isNotEmpty) {
          model = savedModel;
        }
        if (plate.isEmpty && savedNumbers.isNotEmpty) {
          plate = savedLetters.isNotEmpty
              ? '$savedLetters $savedNumbers'
              : savedNumbers;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _carModel = model;
      _carPlate = plate;
    });
  }

  bool _isQidStepDone(AuthProvider? auth) {
    final user = auth?.user;
    if (user == null) return false;
    final hasQidPhotos = (user.idFrontImage?.trim().isNotEmpty ?? false) &&
        (user.idBackImage?.trim().isNotEmpty ?? false);
    return hasQidPhotos ||
        user.idVerificationStatus == IdVerificationStatus.underReview ||
        user.idVerificationStatus == IdVerificationStatus.verified;
  }

  bool get _hasVehicleSpecs =>
      _carModel.trim().length >= 2 && _carPlate.trim().length >= 3;

  Future<void> _uploadDriverDoc({
    required String docType,
    required bool isAr,
  }) async {
    if (_isUploadingDoc) return;
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final fbUid = Firebase.apps.isNotEmpty
        ? fb_auth.FirebaseAuth.instance.currentUser?.uid
        : null;
    final uid = (fbUid != null && fbUid.isNotEmpty)
        ? fbUid
        : (auth?.user.id.trim() ?? '');
    if (uid.isEmpty || uid == 'guest') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى تسجيل الدخول أولاً لرفع المستندات.'
                : 'Please sign in first to upload documents.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isUploadingDoc = true);
    try {
      final picked = await MediaUploadService.instance.pickImage(
        source: ImageSource.gallery,
      );
      if (picked == null) {
        if (mounted) setState(() => _isUploadingDoc = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
      final cleanName = picked.name.trim().isNotEmpty
          ? picked.name.trim()
          : '${docType}_$ts.jpg';
      final ext = cleanName.contains('.')
          ? cleanName.split('.').last.toLowerCase()
          : 'jpg';
      final safeExt = const {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'}
              .contains(ext)
          ? (ext == 'jpeg' ? 'jpg' : ext)
          : 'jpg';
      final result = await MediaUploadService.instance.uploadToPath(
        storagePath: '/driver_verifications/$uid/${docType}_$ts.$safeExt',
        bytes: bytes,
        fileName: '${docType}_$ts.$safeExt',
        mimeType: picked.mimeType,
        allowDevMocks: auth?.isDevMockAuthEnabled ?? false,
        customMetadata: {'docType': docType, 'uid': uid},
      );
      if (!mounted) return;
      setState(() {
        if (docType == 'license_front') {
          _licenseFrontUrl = result.downloadUrl;
        } else if (docType == 'license_back') {
          _licenseBackUrl = result.downloadUrl;
        } else if (docType == 'car_front') {
          _carFrontUrl = result.downloadUrl;
        }
        _isUploadingDoc = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تم رفع المستند بنجاح.' : 'Document uploaded successfully.',
          ),
          backgroundColor: AppColors.teal,
        ),
      );
    } on MediaUploadException catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingDoc = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr ? e.messageAr : e.messageEn),
          backgroundColor: AppColors.danger,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isUploadingDoc = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تعذر رفع المستند. يرجى المحاولة مرة أخرى.'
                : 'Could not upload document. Please try again.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<bool> _submitDriverVerificationToFirestore(
    AuthProvider? auth,
    bool isAr,
  ) async {
    final model = _carModel.trim();
    final plate = _carPlate.trim();
    if (model.length < 2 || plate.length < 3) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'يرجى إدخال نوع المركبة ورقم اللوحة أولاً.'
                  : 'Please enter your vehicle make/model and plate number first.',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return false;
    }

    if (Firebase.apps.isEmpty) return true;
    try {
      final fbUser = fb_auth.FirebaseAuth.instance.currentUser;
      final uid = fbUser?.uid ?? auth?.user.id ?? '';
      if (uid.isEmpty || uid == 'guest' || fbUser == null) return false;

      final db = FirebaseFirestore.instance;
      final rawName =
          auth?.user.fullName.trim() ?? fbUser.displayName?.trim() ?? '';
      final driverName = rawName.length >= 2
          ? rawName.substring(0, rawName.length > 100 ? 100 : rawName.length)
          : (isAr ? 'سائق رفيقك' : 'Rafeeqak Driver');
      final rawGov = auth?.user.governorate?.trim() ?? '';
      final governorate = rawGov.isNotEmpty
          ? rawGov.substring(0, rawGov.length > 50 ? 50 : rawGov.length)
          : 'الرياض';
      final nationalId = auth?.user.nationalId?.trim() ?? '';

      // Single canonical document driver_verifications/{uid} (no duplicate docs)
      final canonicalDocRef = db.collection('driver_verifications').doc(uid);
      final payload = <String, dynamic>{
        'id': uid,
        'driverId': uid,
        'driverName': driverName,
        'governorate': governorate,
        'carModel': model.substring(0, model.length > 100 ? 100 : model.length),
        'carPlate': plate.substring(0, plate.length > 50 ? 50 : plate.length),
        'licenseExpiryDate': '2027-12-31',
        if (nationalId.isNotEmpty) 'nationalId': nationalId,
        if (_licenseFrontUrl != null && _licenseFrontUrl!.isNotEmpty)
          'licenseFrontImage': _licenseFrontUrl,
        if (_licenseBackUrl != null && _licenseBackUrl!.isNotEmpty)
          'licenseBackImage': _licenseBackUrl,
        if (_carFrontUrl != null && _carFrontUrl!.isNotEmpty)
          'carFrontImage': _carFrontUrl,
        'status': 'underReview',
        'submittedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await canonicalDocRef.set(payload);

      await db.collection('users').doc(uid).set(
        {
          'idVerificationStatus': 'underReview',
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر إرسال طلب التوثيق حالياً. حاول مرة أخرى.'
                  : 'Could not submit verification right now. Please try again.',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final auth = Provider.of<AuthProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;

    final bool qidDone = _isQidStepDone(auth);
    final bool drivingLicenseDone = _licenseFrontUrl != null;
    final bool istamaraDone = _licenseBackUrl != null;
    final bool carSpecsDone = _hasVehicleSpecs;
    final bool carPhotoDone = _carFrontUrl != null;

    final int completedSteps = (qidDone ? 1 : 0) +
        (drivingLicenseDone ? 1 : 0) +
        (istamaraDone ? 1 : 0) +
        (carSpecsDone ? 1 : 0) +
        (carPhotoDone ? 1 : 0);

    final bool isReady =
        qidDone && drivingLicenseDone && istamaraDone && carSpecsDone;

    VoidCallback? nextStepAction;
    String nextStepLabel;
    if (!qidDone) {
      nextStepLabel =
          isAr ? 'ابدأ: توثيق الهوية الوطنية / الإقامة' : 'Next: Verify National ID / Iqama';
      nextStepAction = () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const IdVerificationScreen(isOnboarding: false),
          ),
        );
        if (mounted) setState(() {});
      };
    } else if (!drivingLicenseDone) {
      nextStepLabel =
          isAr ? 'التالي: رفع رخصة القيادة' : 'Next: Upload Driving License';
      nextStepAction =
          () => _uploadDriverDoc(docType: 'license_front', isAr: isAr);
    } else if (!istamaraDone) {
      nextStepLabel =
          isAr ? 'التالي: رفع رخصة السيارة (الاستمارة)' : 'Next: Upload Vehicle Istamara';
      nextStepAction =
          () => _uploadDriverDoc(docType: 'license_back', isAr: isAr);
    } else if (!carSpecsDone) {
      nextStepLabel =
          isAr ? 'التالي: إدخال بيانات السيارة' : 'Next: Enter Car Details';
      nextStepAction = () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const DriverCarDetailsScreen(),
          ),
        );
        await _hydrateVehicleDetails();
      };
    } else {
      nextStepLabel = isAr ? 'إرسال للمراجعة' : 'Submit for Review';
      nextStepAction = null;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? _saudiCanvasDark : _saudiCanvasLight,
      appBar: _buildDriverExecutiveAppBar(
        context,
        title: isAr ? 'توثيق السائق' : 'Driver Verification',
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? '$completedSteps من 5 خطوات'
                                        : '$completedSteps of 5 steps completed',
                                    style: AppTypography.title()
                                        .copyWith(fontSize: 16),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (isReady)
                                  MashwarBadge(
                                    type: BadgeType.active,
                                    customLabel: isAr ? 'جاهز للإرسال' : 'Ready',
                                  )
                                else
                                  MashwarBadge(
                                    type: BadgeType.pending,
                                    customLabel:
                                        isAr ? 'مطلوب إكمال' : 'In Progress',
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isAr
                                  ? 'ارفع مستنداتك الحقيقية ليراجعها فريق رفيقك خلال 24 ساعة قبل منح شارة التوثيق.'
                                  : 'Upload your real documents for Rafeeqak Ops review within 24 hours before verification is granted.',
                              style: AppTypography.label(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (_isUploadingDoc) ...[
                              const SizedBox(height: 12),
                              const LinearProgressIndicator(
                                color: AppColors.teal,
                              ),
                            ],
                            const SizedBox(height: AppDimens.space20),

                            Material(
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppDimens.radiusCard,
                                ),
                                side: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  _buildStepTile(
                                    isAr
                                        ? 'الهوية الوطنية / الإقامة'
                                        : 'National ID / Iqama',
                                    isDone: qidDone,
                                    isAr: isAr,
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const IdVerificationScreen(
                                            isOnboarding: false,
                                          ),
                                        ),
                                      );
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                  const Divider(
                                    height: 1,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepTile(
                                    isAr ? 'رخصة القيادة' : 'Driving License',
                                    isDone: drivingLicenseDone,
                                    isAr: isAr,
                                    onTap: () => _uploadDriverDoc(
                                      docType: 'license_front',
                                      isAr: isAr,
                                    ),
                                  ),
                                  const Divider(
                                    height: 1,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepTile(
                                    isAr
                                        ? 'رخصة السيارة (الاستمارة)'
                                        : 'Vehicle License (Istamara)',
                                    isDone: istamaraDone,
                                    isAr: isAr,
                                    onTap: () => _uploadDriverDoc(
                                      docType: 'license_back',
                                      isAr: isAr,
                                    ),
                                  ),
                                  const Divider(
                                    height: 1,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepTile(
                                    carSpecsDone
                                        ? (isAr
                                            ? 'بيانات السيارة ($_carModel · $_carPlate)'
                                            : 'Car Specs ($_carModel · $_carPlate)')
                                        : (isAr
                                            ? 'مواصفات ورقم لوحة السيارة'
                                            : 'Car Specs & Plate Number'),
                                    isDone: carSpecsDone,
                                    isAr: isAr,
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const DriverCarDetailsScreen(),
                                        ),
                                      );
                                      await _hydrateVehicleDetails();
                                    },
                                  ),
                                  const Divider(
                                    height: 1,
                                    color: AppColors.slateBorder,
                                  ),
                                  _buildStepTile(
                                    isAr
                                        ? 'صورة أمامية للمركبة (اختياري)'
                                        : 'Vehicle Front Photo (Optional)',
                                    isDone: carPhotoDone,
                                    isAr: isAr,
                                    onTap: () => _uploadDriverDoc(
                                      docType: 'car_front',
                                      isAr: isAr,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),

                    if (isReady) ...[
                      MashwarButton(
                        key: const ValueKey('driver_verif_submit_btn'),
                        text: isAr ? 'إرسال للمراجعة' : 'Submit for Review',
                        isLoading: _isSubmitting,
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                setState(() => _isSubmitting = true);
                                final ok =
                                    await _submitDriverVerificationToFirestore(
                                  auth,
                                  isAr,
                                );
                                if (!mounted) return;
                                setState(() => _isSubmitting = false);
                                if (!ok) return;
                                if (auth != null) {
                                  final currentOcc =
                                      auth.user.occupation?.trim() ?? '';
                                  if (!currentOcc.contains('كابتن') &&
                                      !currentOcc.contains('Driver')) {
                                    auth.updateProfile(
                                      occupation: currentOcc.isNotEmpty
                                          ? '$currentOcc · سائق قيد المراجعة'
                                          : (isAr
                                              ? 'سائق قيد المراجعة'
                                              : 'Driver Under Review'),
                                    );
                                  }
                                }
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const DriverStatusScreen(
                                      statusType: DriverStatusType.underReview,
                                    ),
                                  ),
                                );
                              },
                      ),
                    ] else ...[
                      MashwarButton(
                        key: const ValueKey('driver_verif_continue_btn'),
                        text: nextStepLabel,
                        onPressed: _isUploadingDoc ? null : nextStepAction,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepTile(
    String title, {
    required bool isDone,
    required bool isAr,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(
        isDone
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: isDone ? AppColors.teal : AppColors.textSecondary,
      ),
      title: Text(
        title,
        style: AppTypography.body().copyWith(fontWeight: FontWeight.w600),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MashwarBadge(
            type: isDone ? BadgeType.verified : BadgeType.pending,
            customLabel:
                isDone ? (isAr ? 'تم' : 'Done') : (isAr ? 'مطلوب' : 'Required'),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

// Page 39: بيانات السيارة (Car Details Specifications)
class DriverCarDetailsScreen extends StatefulWidget {
  const DriverCarDetailsScreen({super.key});

  @override
  State<DriverCarDetailsScreen> createState() => _DriverCarDetailsScreenState();
}

class _DriverCarDetailsScreenState extends State<DriverCarDetailsScreen> {
  static const String _otherModelKey = 'other_model';
  static const String _otherColorKey = 'other_color';

  static const List<(String key, String ar, String en)> _modelPresets = [
    ('تويوتا كامري 2024', 'تويوتا كامري 2024', 'Toyota Camry 2024'),
    ('تويوتا لاندكروزر', 'تويوتا لاندكروزر', 'Toyota Land Cruiser'),
    ('نيسان باترول', 'نيسان باترول', 'Nissan Patrol'),
    (_otherModelKey, 'أخرى (طراز مخصص)', 'Other (Custom Model)'),
  ];

  static const List<(String key, String ar, String en)> _colorPresets = [
    ('أبيض لؤلؤي', 'أبيض لؤلؤي', 'Pearl White'),
    ('فضي', 'فضي', 'Silver'),
    ('أسود', 'أسود', 'Black'),
    (_otherColorKey, 'أخرى (لون مخصص)', 'Other (Custom Color)'),
  ];

  final TextEditingController _modelController =
      TextEditingController(text: 'تويوتا كامري 2024');
  final TextEditingController _colorController =
      TextEditingController(text: 'أبيض لؤلؤي');
  final TextEditingController _plateController =
      TextEditingController(text: 'السعودية 482910');

  String _selectedModelPreset = 'تويوتا كامري 2024';
  String _selectedColorPreset = 'أبيض لؤلؤي';
  int _seatsCount = 3;
  String? _plateError;
  String? _modelError;

  @override
  void dispose() {
    _modelController.dispose();
    _colorController.dispose();
    _plateController.dispose();
    super.dispose();
  }

  void _save(bool isAr) {
    final model = _modelController.text.trim();
    final color = _colorController.text.trim();
    final plate = _plateController.text.trim();

    if (model.length < 2 || color.length < 2) {
      setState(() {
        _modelError = isAr
            ? 'أدخل الطراز واللون بشكل صحيح'
            : 'Enter valid model and color';
      });
      return;
    }
    if (plate.length < 4) {
      setState(() {
        _modelError = null;
        _plateError = isAr ? 'رقم اللوحة غير صحيح' : 'Invalid plate number';
      });
      return;
    }

    setState(() {
      _modelError = null;
      _plateError = null;
    });

    final summary = '$model · $color · $plate · $_seatsCount مقاعد';
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    auth?.updateProfile(
      tripVibe: summary,
      occupation: '$model ($plate)',
    );

    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance()
            .timeout(const Duration(milliseconds: 120));
        await prefs.setString('mashwar_vehicle_model', model);
        await prefs.setString('mashwar_vehicle_color', color);
        await prefs.setInt('mashwar_vehicle_seats', _seatsCount);
      } catch (_) {}
    }());

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم حفظ بيانات السيارة بنجاح' : 'Car specifications saved',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
    Navigator.of(context).pop(summary);
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;

    return Scaffold(
      backgroundColor: isDark ? _saudiCanvasDark : _saudiCanvasLight,
      appBar: _buildDriverExecutiveAppBar(
        context,
        title: isAr ? 'بيانات السيارة' : 'Car Specifications',
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isAr ? 'النوع والموديل' : 'Make & Model',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _modelPresets.map((preset) {
                              final isOther = preset.$1 == _otherModelKey;
                              return MashwarChip(
                                key: isOther
                                    ? const ValueKey(
                                        'driver_car_model_other_chip',
                                      )
                                    : null,
                                label: isAr ? preset.$2 : preset.$3,
                                isSelected: _selectedModelPreset == preset.$1,
                                onTap: () {
                                  setState(() {
                                    _selectedModelPreset = preset.$1;
                                    if (isOther) {
                                      _modelController.clear();
                                    } else {
                                      _modelController.text = preset.$1;
                                    }
                                    _modelError = null;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const ValueKey('driver_car_model_input'),
                            controller: _modelController,
                            style: AppTypography.body(),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.slateBg,
                              hintText: isAr
                                  ? 'أدخل الطراز وسنة الصنع'
                                  : 'Enter make, model & year',
                              errorText: _modelError,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDimens.space16),

                          Text(
                            isAr ? 'اللون' : 'Color',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _colorPresets.map((preset) {
                              final isOther = preset.$1 == _otherColorKey;
                              return MashwarChip(
                                key: isOther
                                    ? const ValueKey(
                                        'driver_car_color_other_chip',
                                      )
                                    : null,
                                label: isAr ? preset.$2 : preset.$3,
                                isSelected: _selectedColorPreset == preset.$1,
                                onTap: () {
                                  setState(() {
                                    _selectedColorPreset = preset.$1;
                                    if (isOther) {
                                      _colorController.clear();
                                    } else {
                                      _colorController.text = preset.$1;
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const ValueKey('driver_car_color_input'),
                            controller: _colorController,
                            style: AppTypography.body(),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.slateBg,
                              hintText: isAr
                                  ? 'أدخل لون المركبة'
                                  : 'Enter vehicle color',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDimens.space16),

                          Text(
                            isAr ? 'رقم اللوحة' : 'License Plate',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            key: const ValueKey('driver_car_plate_input'),
                            controller: _plateController,
                            style: AppTypography.body(),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.slateBg,
                              errorText: _plateError,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.slateBorder,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),

                    Container(
                      padding: const EdgeInsets.all(AppDimens.space16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusCard,
                        ),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isAr ? 'عدد المقاعد للركاب' : 'Passenger Seats',
                              style: AppTypography.body(),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: _seatsCount > 1
                                    ? () => setState(() => _seatsCount--)
                                    : null,
                                icon: const Icon(
                                  Icons.remove_circle_outline,
                                  color: AppColors.navy,
                                ),
                              ),
                              Text(
                                '$_seatsCount',
                                style: AppTypography.title(),
                              ),
                              IconButton(
                                onPressed: _seatsCount < 6
                                    ? () => setState(() => _seatsCount++)
                                    : null,
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  color: AppColors.navy,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr
                          ? 'بدون مقعد السائق.'
                          : 'Excluding driver seat.',
                      style: AppTypography.label(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),

                    MashwarButton(
                      key: const ValueKey('driver_car_save_btn'),
                      text: isAr ? 'حفظ' : 'Save',
                      onPressed: () => _save(isAr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Page 40: 5 حالات لحساب السائق (Driver Verification Status Variants)
enum DriverStatusType {
  underReview,
  approved,
  rejected,
  suspended,
  expired,
}

class DriverStatusScreen extends StatelessWidget {
  final DriverStatusType statusType;
  const DriverStatusScreen({
    super.key,
    this.statusType = DriverStatusType.approved,
  });

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;

    String title;
    String subtitle;
    IconData icon;
    Color iconColor;
    Color bgColor;
    String? reason;
    String primaryBtnText;
    VoidCallback onPrimary;

    switch (statusType) {
      case DriverStatusType.underReview:
        title = isAr ? 'نراجع بياناتك حالياً' : 'Reviewing your data';
        subtitle = isAr
            ? 'تكتمل المراجعة خلال 24 ساعة، وسنبلّغك بالنتيجة.'
            : 'Completed within 24 hours, you will receive an alert.';
        icon = Icons.hourglass_top_rounded;
        iconColor = AppColors.navy;
        bgColor = AppColors.cobaltSurface;
        primaryBtnText = isAr ? 'حسناً' : 'Got it';
        onPrimary = () => Navigator.of(context).pop();
        break;
      case DriverStatusType.approved:
        title = isAr ? 'تم توثيقك بنجاح' : 'You are Verified!';
        subtitle = isAr
            ? 'يمكنك الآن نشر رحلاتك واستقبال الركاب والطرود.'
            : 'You can publish rides and accept passengers now.';
        icon = Icons.check_circle_rounded;
        iconColor = AppColors.teal;
        bgColor = AppColors.tealSurface;
        primaryBtnText = isAr ? 'انشر أول رحلة' : 'Publish First Ride';
        onPrimary = () {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const PublishRideScreen()),
          );
        };
        break;
      case DriverStatusType.rejected:
        final customReason = Provider.of<AuthProvider?>(context)
                ?.user
                .idRejectionReason
                ?.trim() ??
            '';
        title = isAr
            ? 'لم نتمكن من توثيق حسابك'
            : 'Could not verify account';
        subtitle = isAr
            ? 'عدّل البيانات وأعد الإرسال.'
            : 'Please update your documents and resubmit.';
        reason = customReason.isNotEmpty
            ? (isAr ? 'السبب: $customReason' : 'Reason: $customReason')
            : (isAr
                ? 'السبب: صورة الرخصة غير واضحة'
                : 'Reason: Driving license photo was blurry');
        icon = Icons.cancel_rounded;
        iconColor = AppColors.danger;
        bgColor = AppColors.dangerBg;
        primaryBtnText = isAr ? 'عدّل وأعد الإرسال' : 'Edit & Resubmit';
        onPrimary = () {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const DriverVerificationStepsScreen(),
            ),
          );
        };
        break;
      case DriverStatusType.suspended:
        title = isAr ? 'حسابك موقوف مؤقتاً' : 'Account Temporarily Suspended';
        subtitle = isAr
            ? 'يراجعها فريق الدعم لحل البلاغات.'
            : 'Our safety team is currently investigating open reports.';
        reason = isAr
            ? 'السبب: بلاغات قيد المراجعة'
            : 'Reason: Open reports under review';
        icon = Icons.warning_amber_rounded;
        iconColor = AppColors.danger;
        bgColor = AppColors.dangerBg;
        primaryBtnText = isAr ? 'تواصل مع الدعم' : 'Contact Support';
        onPrimary = () async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          final uri = Uri(scheme: 'tel', path: '920004400');
          final ok = await launchMashwarExternalUri(uri);
          if (!ok) {
            messenger?.showSnackBar(
              SnackBar(
                content: Text(
                  isAr
                      ? 'تواصل مع دعم رفيقك على 9200 04400'
                      : 'Contact RAFEEQAK support at 9200 04400',
                ),
                backgroundColor: AppColors.navy,
              ),
            );
          }
        };
        break;
      case DriverStatusType.expired:
        title = isAr ? 'انتهت صلاحية رخصتك' : 'License Expired';
        subtitle = isAr
            ? 'ارفع رخصة سارية لتتمكن من نشر الرحلات.'
            : 'Please upload a renewed valid license to continue offering rides.';
        reason = isAr
            ? 'انتهت في: 1 أكتوبر 2026'
            : 'Expired on: Oct 1, 2026';
        icon = Icons.event_busy_rounded;
        iconColor = AppColors.danger;
        bgColor = AppColors.dangerBg;
        primaryBtnText = isAr ? 'ارفع الرخصة' : 'Upload License';
        onPrimary = () {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const DriverVerificationStepsScreen(),
            ),
          );
        };
        break;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;

    return Scaffold(
      backgroundColor: isDark ? _saudiCanvasDark : _saudiCanvasLight,
      appBar: _buildDriverExecutiveAppBar(
        context,
        leadingIcon: Icons.close_rounded,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, 2000.0),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Container(
                    padding: const EdgeInsets.all(AppDimens.space24),
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                      boxShadow: isDark
                          ? const []
                          : [
                              BoxShadow(
                                color: _saudiNavy.withValues(alpha: 0.04),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                    ),
                    child: MashwarFadeSlideIn(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: bgColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: iconColor.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Icon(icon, color: iconColor, size: 40),
                            ),
                          ),
                          const SizedBox(height: AppDimens.space20),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: AppTypography.largeTitle(),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySecondary(),
                          ),
                          if (reason != null) ...[
                            const SizedBox(height: AppDimens.space16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.dangerBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      AppColors.danger.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                reason,
                                textAlign: TextAlign.center,
                                style: AppTypography.label(
                                  color: AppColors.danger,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppDimens.space24),
                          MashwarButton(
                            text: primaryBtnText,
                            onPressed: onPrimary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
