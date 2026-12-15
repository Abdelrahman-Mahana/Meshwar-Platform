import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../data/models/admin_platform_models.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

enum _SettingsCategory {
  all,
  system,
  services,
  pricing,
  safety,
  notifications,
  regional,
  supportBackup,
}

class _FlagControlSpec {
  final String key;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final String flagCategory;
  final bool defaultEnabled;
  final IconData icon;
  final Color color;

  const _FlagControlSpec({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.flagCategory,
    required this.defaultEnabled,
    required this.icon,
    required this.color,
  });
}

class _ParamControlSpec {
  final String key;
  final String nameAr;
  final String nameEn;
  final String unitAr;
  final String unitEn;
  final String defaultValue;
  final String descAr;
  final String descEn;
  final String settingCategory;
  final bool isNumeric;
  final IconData icon;
  final Color color;

  const _ParamControlSpec({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.unitAr,
    required this.unitEn,
    required this.defaultValue,
    required this.descAr,
    required this.descEn,
    required this.settingCategory,
    this.isNumeric = true,
    required this.icon,
    required this.color,
  });
}

class _SaudiCitySpec {
  final String code;
  final String nameAr;
  final String nameEn;

  const _SaudiCitySpec(this.code, this.nameAr, this.nameEn);
}

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  // ── 1. System & Availability Toggles & Params ──
  static const List<_FlagControlSpec> _systemFlags = [
    _FlagControlSpec(
      key: 'system_open_registrations',
      nameAr: 'فتح التسجيل للمستخدمين الجدد',
      nameEn: 'Open New Registrations',
      descAr: 'السماح بإنشاء حسابات جديدة للركاب والسائقين عبر التطبيق',
      descEn: 'Allow new rider and driver accounts to register in the app',
      flagCategory: 'infra',
      defaultEnabled: true,
      icon: Icons.person_add_alt_1_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _FlagControlSpec(
      key: 'system_guest_parcel_tracking',
      nameAr: 'تتبع الطرود للزوار (/track/)',
      nameEn: 'Guest Parcel Tracking (/track/)',
      descAr: 'تمكين صفحة التتبع العامة لروابط الطرود بدون تسجيل دخول',
      descEn: 'Enable public /track/ parcel status links without login',
      flagCategory: 'infra',
      defaultEnabled: true,
      icon: Icons.track_changes_rounded,
      color: AppColors.teal,
    ),
    _FlagControlSpec(
      key: 'system_force_update_gate',
      nameAr: 'بوابة التحديث الإجباري',
      nameEn: 'Force Update Gate',
      descAr: 'إلزام الإصدارات الأقدم من الحد الأدنى بالتحديث قبل الاستخدام',
      descEn: 'Require clients below the minimum app version to update',
      flagCategory: 'infra',
      defaultEnabled: false,
      icon: Icons.system_update_rounded,
      color: AppColors.coral,
    ),
  ];

  static const _ParamControlSpec _minAppVersionSpec = _ParamControlSpec(
    key: 'min_app_version',
    nameAr: 'الحد الأدنى لإصدار التطبيق',
    nameEn: 'Minimum App Version',
    unitAr: 'v',
    unitEn: 'v',
    defaultValue: '2.4.0',
    descAr: 'أدنى نسخة تطبيق مسموح لها بالاتصال عند تفعيل بوابة التحديث',
    descEn: 'Lowest mobile build version permitted when Force Update is active',
    settingCategory: 'system',
    isNumeric: false,
    icon: Icons.verified_outlined,
    color: AppColors.navy,
  );

  // ── 2. Core Services & Feature Flags (10 Modules) ──
  static const List<_FlagControlSpec> _serviceFlags = [
    _FlagControlSpec(
      key: 'feature_rides',
      nameAr: 'الرحلات التشاركية',
      nameEn: 'Shared Rides',
      descAr: 'تمكين نشر وحجز مقاعد الرحلات بين المدن السعودية',
      descEn: 'Enable intercity carpool publishing and seat booking',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.directions_car_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _FlagControlSpec(
      key: 'feature_parcels',
      nameAr: 'الطرود عبر المسافرين',
      nameEn: 'Route Parcels',
      descAr: 'إرسال الطرود والأمانات مع المسافرين بكود OTP مزدوج',
      descEn: 'Send packages with verified travelers using dual OTP handover',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.inventory_2_rounded,
      color: AppColors.teal,
    ),
    _FlagControlSpec(
      key: 'feature_worksite_tasks',
      nameAr: 'توريد المواقع والمهام',
      nameEn: 'Worksite Supply',
      descAr: 'طلبات توريد المواقع الميدانية والمقاولين والمهام والإنابة',
      descEn: 'Field supply deliveries, errands, and contractor tasks',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.engineering_rounded,
      color: AppColors.gold,
    ),
    _FlagControlSpec(
      key: 'feature_board_ads',
      nameAr: 'لوحة الإعلانات والطلبات',
      nameEn: 'Board Ads',
      descAr: 'نشر الطلبات المفتوحة وتلقي العروض التنافسية على لوحة رفيقك',
      descEn: 'Open request board and competitive provider offers',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.campaign_rounded,
      color: AppColors.coral,
    ),
    _FlagControlSpec(
      key: 'feature_voice_calls',
      nameAr: 'المكالمات الصوتية WebRTC',
      nameEn: 'WebRTC Voice Calls',
      descAr: 'التواصل الصوتي المشفر المباشر داخل التطبيق بين الطرفين',
      descEn: 'Encrypted in-app WebRTC voice calling between parties',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.call_rounded,
      color: AppColors.info,
    ),
    _FlagControlSpec(
      key: 'feature_google_auth',
      nameAr: 'التسجيل بحساب جوجل',
      nameEn: 'Google Sign-In',
      descAr: 'إتاحة الدخول السريع عبر حساب Google للمستخدمين',
      descEn: 'Allow one-tap sign-in via Google accounts',
      flagCategory: 'auth',
      defaultEnabled: true,
      icon: Icons.login_rounded,
      color: AppColors.navy,
    ),
    _FlagControlSpec(
      key: 'feature_phone_otp_auth',
      nameAr: 'الدخول برمز الجوال OTP',
      nameEn: 'Phone OTP Auth',
      descAr: 'تفعيل التحقق برسائل SMS لرقم الجوال السعودي (+966)',
      descEn: 'Enable SMS OTP authentication for Saudi mobile numbers (+966)',
      flagCategory: 'auth',
      defaultEnabled: true,
      icon: Icons.sms_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _FlagControlSpec(
      key: 'ladies_only_corridor_mode',
      nameAr: 'فلتر "السيدات فقط"',
      nameEn: 'Ladies-Only Filter',
      descAr: 'تخصيص كابتن سيدة لمشاوير الأسر والسيدات في كافة المناطق',
      descEn: 'Routes family & ladies-only requests to verified female drivers',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.shield_moon_rounded,
      color: Color(0xFF8B5CF6),
    ),
    _FlagControlSpec(
      key: 'feature_instant_booking',
      nameAr: 'الحجز الفوري للمقاعد',
      nameEn: 'Instant Booking',
      descAr: 'تأكيد المقعد تلقائياً دون انتظار موافقة يدوية من السائق',
      descEn: 'Confirm seats automatically without manual driver approval',
      flagCategory: 'operations',
      defaultEnabled: true,
      icon: Icons.bolt_rounded,
      color: AppColors.gold,
    ),
    _FlagControlSpec(
      key: 'feature_live_traffic_layer',
      nameAr: 'طبقة الازدحام المروري الحي',
      nameEn: 'Live Traffic Layer',
      descAr: 'عرض حالة الطرق والازدحام اللحظي على خرائط المسارات',
      descEn: 'Render live road congestion overlays on route maps',
      flagCategory: 'geo',
      defaultEnabled: true,
      icon: Icons.traffic_rounded,
      color: AppColors.teal,
    ),
  ];

  // ── 3. Pricing, Commission & Financial Limits (SAR) ──
  static const List<_ParamControlSpec> _pricingSpecs = [
    _ParamControlSpec(
      key: 'platform_commission_pct',
      nameAr: 'نسبة عمولة المنصة %',
      nameEn: 'Platform Commission %',
      unitAr: '%',
      unitEn: '%',
      defaultValue: '15',
      descAr: 'النسبة التشغيلية المعتمدة على الرحلات والخدمات الأساسية',
      descEn: 'Standard platform take rate across rides & services',
      settingCategory: 'pricing',
      icon: Icons.percent_rounded,
      color: AppColors.gold,
    ),
    _ParamControlSpec(
      key: 'min_seat_price_sar',
      nameAr: 'الحد الأدنى لسعر المقعد',
      nameEn: 'Ride Min Seat Price',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '25',
      descAr: 'أدنى تسعيرة مسموح بها لحجز المقعد في الرحلات بين المدن',
      descEn: 'Minimum allowed fare per seat on intercity rides',
      settingCategory: 'pricing',
      icon: Icons.airline_seat_recline_normal_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _ParamControlSpec(
      key: 'max_seat_price_sar',
      nameAr: 'الحد الأقصى لسعر المقعد',
      nameEn: 'Ride Max Seat Price',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '450',
      descAr: 'السقف الأعلى المسموح به لتسعيرة المقعد الواحد لمنع المغالاة',
      descEn: 'Upper fare cap per seat to prevent price gouging',
      settingCategory: 'pricing',
      icon: Icons.price_check_rounded,
      color: AppColors.navy,
    ),
    _ParamControlSpec(
      key: 'delivery_base_fee_sar',
      nameAr: 'الرسوم الأساسية للطرد',
      nameEn: 'Parcel Base Fee',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '18',
      descAr: 'الرسوم الافتتاحية لتوصيل الطرود والأمانات داخل المملكة',
      descEn: 'Base delivery fee for traveler parcels across KSA',
      settingCategory: 'pricing',
      icon: Icons.local_shipping_rounded,
      color: AppColors.teal,
    ),
    _ParamControlSpec(
      key: 'worksite_service_fee_pct',
      nameAr: 'نسبة رسوم توريد المواقع %',
      nameEn: 'Worksite Service Fee %',
      unitAr: '%',
      unitEn: '%',
      defaultValue: '10',
      descAr: 'نسبة خدمة المنصة على طلبات التوريد الميداني والمقاولين',
      descEn: 'Platform service fee applied to worksite supply orders',
      settingCategory: 'pricing',
      icon: Icons.construction_rounded,
      color: AppColors.gold,
    ),
    _ParamControlSpec(
      key: 'min_withdrawal_sar',
      nameAr: 'الحد الأدنى للسحب',
      nameEn: 'Min Withdrawal',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '100',
      descAr: 'أقل رصيد متاح لطلب التحويل البنكي لمحفظة الكابتن',
      descEn: 'Minimum wallet balance required to request a bank payout',
      settingCategory: 'pricing',
      icon: Icons.account_balance_wallet_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _ParamControlSpec(
      key: 'max_daily_wallet_topup_sar',
      nameAr: 'الحد اليومي لشحن المحفظة',
      nameEn: 'Max Daily Wallet Top-up',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '5000',
      descAr: 'السقف اليومي للشحن عبر مدى / Apple Pay للامتثال المالي',
      descEn: 'Daily Mada / Apple Pay top-up ceiling for compliance',
      settingCategory: 'pricing',
      icon: Icons.credit_score_rounded,
      color: AppColors.info,
    ),
    _ParamControlSpec(
      key: 'free_launch_rides_quota',
      nameAr: 'حصة الرحلات المجانية للإطلاق',
      nameEn: 'Free Launch Rides Quota',
      unitAr: 'رحلات',
      unitEn: 'rides',
      defaultValue: '3',
      descAr: 'عدد الرحلات المعفاة من العمولة للمستخدمين الجدد عند الإطلاق',
      descEn: 'Commission-free launch rides granted to new accounts',
      settingCategory: 'pricing',
      icon: Icons.card_giftcard_rounded,
      color: AppColors.coral,
    ),
  ];

  // ── 4. Safety, Trust & KYC Policies ──
  static const List<_FlagControlSpec> _safetyFlags = [
    _FlagControlSpec(
      key: 'safety_strict_manual_kyc',
      nameAr: 'توثيق يدوي صارم للسائقين (بدون تفعيل تلقائي)',
      nameEn: 'Strict Manual Driver KYC (Zero Auto-Verify)',
      descAr: 'يمنع التفعيل التلقائي ويشترط مراجعة واعتماد فريق التوثيق يدوياً',
      descEn: 'Blocks auto-approval; requires human compliance review for drivers',
      flagCategory: 'security',
      defaultEnabled: true,
      icon: Icons.verified_user_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _FlagControlSpec(
      key: 'strict_qid_for_escrow',
      nameAr: 'التحقق من الهوية الوطنية / الإقامة (10 أرقام)',
      nameEn: 'Saudi National ID / Iqama 10-Digit Verification',
      descAr: 'إلزام التحقق من رقم الهوية الوطنية (1) أو الإقامة (2) بـ 10 أرقام',
      descEn: 'Enforces 10-digit Saudi National ID / Iqama format & KYC match',
      flagCategory: 'security',
      defaultEnabled: true,
      icon: Icons.badge_rounded,
      color: AppColors.navy,
    ),
    _FlagControlSpec(
      key: 'safety_dual_otp_qr_parcels',
      nameAr: 'إلزامية رمز OTP و QR المزدوج للطرود',
      nameEn: 'Mandatory Dual OTP/QR for Parcels',
      descAr: 'يتطلب التحقق بكود الاستلام والتسليم عند استلام وتسليم كل طرد',
      descEn: 'Requires pickup & drop-off OTP/QR verification on all parcels',
      flagCategory: 'security',
      defaultEnabled: true,
      icon: Icons.qr_code_scanner_rounded,
      color: AppColors.teal,
    ),
    _FlagControlSpec(
      key: 'safety_worksite_6char_code',
      nameAr: 'كود تسليم توريد المواقع (6 خانات)',
      nameEn: 'Worksite 6-Char Handover Code',
      descAr: 'إلزام رمز تسليم مكون من 6 خانات لتأكيد وصول مواد التوريد للموقع',
      descEn: 'Enforces 6-character handover code before closing supply orders',
      flagCategory: 'security',
      defaultEnabled: true,
      icon: Icons.pin_rounded,
      color: AppColors.gold,
    ),
  ];

  static const List<_ParamControlSpec> _safetyParams = [
    _ParamControlSpec(
      key: 'auto_suspend_strike_limit',
      nameAr: 'حد المخالفات للإيقاف التلقائي',
      nameEn: 'Auto-Suspend Strike Limit',
      unitAr: 'مخالفات',
      unitEn: 'strikes',
      defaultValue: '3',
      descAr: 'عدد البلاغات المؤكدة التي تؤدي لإيقاف الحساب تلقائياً للمراجعة',
      descEn: 'Confirmed strikes triggering automatic account suspension',
      settingCategory: 'security',
      icon: Icons.gavel_rounded,
      color: AppColors.coral,
    ),
    _ParamControlSpec(
      key: 'sos_emergency_hotline',
      nameAr: 'رقم الطوارئ الموحد SOS',
      nameEn: 'SOS Emergency Hotline',
      unitAr: 'KSA',
      unitEn: 'KSA',
      defaultValue: '911',
      descAr: 'رقم الاتصال السريع المربوط بزر الاستغاثة SOS داخل الرحلة',
      descEn: 'Emergency number dialed from the in-ride SOS safety button',
      settingCategory: 'security',
      isNumeric: false,
      icon: Icons.emergency_rounded,
      color: AppColors.coral,
    ),
  ];

  // ── 5. Notifications & Global In-App Broadcast ──
  static const List<_FlagControlSpec> _notificationFlags = [
    _FlagControlSpec(
      key: 'notif_push_master',
      nameAr: 'المفتاح الرئيسي لإشعارات الدفع (Push)',
      nameEn: 'Push Notifications Master',
      descAr: 'إرسال إشعارات Firebase FCM الفورية لحالات الحجز والطرود',
      descEn: 'Master switch for Firebase FCM push notifications to devices',
      flagCategory: 'notifications',
      defaultEnabled: true,
      icon: Icons.notifications_active_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _FlagControlSpec(
      key: 'notif_admin_realtime_alerts',
      nameAr: 'تنبيهات المشرفين اللحظية',
      nameEn: 'Admin Real-Time Alerts',
      descAr: 'إشعار فوري للوحة الإدارة عند طلبات التوثيق وبلاغات SOS',
      descEn: 'Real-time admin console alerts for KYC submissions & SOS flags',
      flagCategory: 'notifications',
      defaultEnabled: true,
      icon: Icons.radar_rounded,
      color: AppColors.gold,
    ),
    _FlagControlSpec(
      key: 'notif_outbound_email_queue',
      nameAr: 'طابور البريد الإلكتروني الصادر',
      nameEn: 'Outbound Email Queue',
      descAr: 'إرسال الفواتير وتأكيدات التوثيق عبر البريد الإلكتروني',
      descEn: 'Deliver receipts, invoices, and KYC updates via email queue',
      flagCategory: 'notifications',
      defaultEnabled: true,
      icon: Icons.mark_email_read_rounded,
      color: AppColors.info,
    ),
  ];

  // ── 6. Regional & Coverage ──
  static const List<_ParamControlSpec> _regionalParams = [
    _ParamControlSpec(
      key: 'default_country_code',
      nameAr: 'الدولة الافتراضية',
      nameEn: 'Default Country',
      unitAr: 'ISO',
      unitEn: 'ISO',
      defaultValue: 'SA',
      descAr: 'رمز الدولة المعتمد للبحث والترقيم والهاتف (+966)',
      descEn: 'Default ISO country code for geocoding and phone formatting',
      settingCategory: 'geo',
      isNumeric: false,
      icon: Icons.flag_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _ParamControlSpec(
      key: 'default_currency_code',
      nameAr: 'العملة المعتمدة',
      nameEn: 'Currency',
      unitAr: '',
      unitEn: '',
      defaultValue: 'SAR / ر.س',
      descAr: 'العملة الرسمية المعروضة في الأسعار والمحفظة والفواتير',
      descEn: 'Official display currency across fares, wallets, and invoices',
      settingCategory: 'geo',
      isNumeric: false,
      icon: Icons.payments_rounded,
      color: AppColors.gold,
    ),
    _ParamControlSpec(
      key: 'default_map_center',
      nameAr: 'مركز الخريطة الافتراضي (الرياض)',
      nameEn: 'Default Map Center (Riyadh)',
      unitAr: 'Lat,Lng',
      unitEn: 'Lat,Lng',
      defaultValue: '24.7136, 46.6753',
      descAr: 'إحداثيات نقطة البداية للخرائط عند عدم توفر موقع المستخدم',
      descEn: 'Fallback map coordinates when user GPS is unavailable',
      settingCategory: 'geo',
      isNumeric: false,
      icon: Icons.my_location_rounded,
      color: AppColors.teal,
    ),
    _ParamControlSpec(
      key: 'max_search_radius_km',
      nameAr: 'أقصى نطاق بحث',
      nameEn: 'Max Search Radius',
      unitAr: 'كم',
      unitEn: 'km',
      defaultValue: '120',
      descAr: 'أبعد مسافة بحث مقترحة للرحلات والطرود حول نقطة الانطلاق',
      descEn: 'Maximum search radius around departure point for matching',
      settingCategory: 'geo',
      isNumeric: true,
      icon: Icons.explore_rounded,
      color: AppColors.info,
    ),
  ];

  static const List<_SaudiCitySpec> _saudiCities = [
    _SaudiCitySpec('riyadh', 'الرياض', 'Riyadh'),
    _SaudiCitySpec('jeddah', 'جدة', 'Jeddah'),
    _SaudiCitySpec('dammam', 'الدمام', 'Dammam'),
    _SaudiCitySpec('makkah', 'مكة المكرمة', 'Makkah'),
    _SaudiCitySpec('madinah', 'المدينة المنورة', 'Madinah'),
    _SaudiCitySpec('khobar', 'الخبر', 'Khobar'),
    _SaudiCitySpec('taif', 'الطائف', 'Taif'),
    _SaudiCitySpec('abha', 'أبها', 'Abha'),
    _SaudiCitySpec('tabuk', 'تبوك', 'Tabuk'),
    _SaudiCitySpec('qassim', 'القصيم', 'Qassim'),
    _SaudiCitySpec('hail', 'حائل', 'Hail'),
    _SaudiCitySpec('jubail', 'الجبيل', 'Jubail'),
    _SaudiCitySpec('alahsa', 'الأحساء', 'Al-Ahsa'),
    _SaudiCitySpec('najran', 'نجران', 'Najran'),
  ];

  static const String _defaultActiveCitiesCsv =
      'riyadh,jeddah,dammam,makkah,madinah,khobar,taif,abha,tabuk,qassim';

  // ── 7. Support, Branding & Legal ──
  static const List<_ParamControlSpec> _supportParams = [
    _ParamControlSpec(
      key: 'support_email',
      nameAr: 'بريد الدعم الفني الرسمي',
      nameEn: 'Support Email',
      unitAr: '',
      unitEn: '',
      defaultValue: 'info@mashwar.sa',
      descAr: 'البريد الرسمي لاستقبال استفسارات المستخدمين والشركاء',
      descEn: 'Official contact email displayed in Help & Legal screens',
      settingCategory: 'support',
      isNumeric: false,
      icon: Icons.alternate_email_rounded,
      color: AppColors.navy,
    ),
    _ParamControlSpec(
      key: 'support_whatsapp_phone',
      nameAr: 'واتساب / هاتف الدعم',
      nameEn: 'Support WhatsApp / Phone',
      unitAr: '',
      unitEn: '',
      defaultValue: '+966 50 000 0000',
      descAr: 'رقم التواصل المباشر لفريق خدمة العملاء في المملكة',
      descEn: 'Direct WhatsApp & phone helpline for KSA customer support',
      settingCategory: 'support',
      isNumeric: false,
      icon: Icons.support_agent_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _ParamControlSpec(
      key: 'privacy_policy_url',
      nameAr: 'رابط سياسة الخصوصية',
      nameEn: 'Privacy Policy URL',
      unitAr: '',
      unitEn: '',
      defaultValue: 'https://mashwar.sa/privacy',
      descAr: 'الرابط العام لسياسة حماية البيانات والخصوصية للمستخدمين',
      descEn: 'Public privacy policy URL linked in onboarding & settings',
      settingCategory: 'legal',
      isNumeric: false,
      icon: Icons.privacy_tip_rounded,
      color: AppColors.teal,
    ),
    _ParamControlSpec(
      key: 'terms_of_service_url',
      nameAr: 'رابط الشروط والأحكام',
      nameEn: 'Terms of Service URL',
      unitAr: '',
      unitEn: '',
      defaultValue: 'https://mashwar.sa/terms',
      descAr: 'الرابط المعتمد لاتفاقية الاستخدام وشروط النقل والتوصيل',
      descEn: 'Public Terms & Conditions URL for riders and providers',
      settingCategory: 'legal',
      isNumeric: false,
      icon: Icons.description_rounded,
      color: AppColors.gold,
    ),
  ];

  final TextEditingController _globalSearchCtrl = TextEditingController();
  final TextEditingController _bannerArCtrl = TextEditingController();
  final TextEditingController _bannerEnCtrl = TextEditingController();
  final TextEditingController _paramSearchCtrl = TextEditingController();
  final Map<String, TextEditingController> _paramCtrls = {};

  bool _controllersSeeded = false;
  _SettingsCategory _selectedCategory = _SettingsCategory.all;
  String _globalSearch = '';
  String _paramSearch = '';

  List<_ParamControlSpec> get _allParamSpecs => [
        _minAppVersionSpec,
        ..._pricingSpecs,
        ..._safetyParams,
        ..._regionalParams,
        ..._supportParams,
      ];

  @override
  void dispose() {
    _globalSearchCtrl.dispose();
    _bannerArCtrl.dispose();
    _bannerEnCtrl.dispose();
    _paramSearchCtrl.dispose();
    for (final c in _paramCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _seedControllers(AdminProvider admin) {
    _bannerArCtrl.text = admin.broadcastBanner.messageAr;
    _bannerEnCtrl.text = admin.broadcastBanner.messageEn;
    for (final spec in _allParamSpecs) {
      final val = _currentSettingValue(admin, spec.key, spec.defaultValue);
      if (_paramCtrls.containsKey(spec.key)) {
        _paramCtrls[spec.key]!.text = val;
      } else {
        _paramCtrls[spec.key] = TextEditingController(text: val);
      }
    }
    _controllersSeeded = true;
  }

  void _showFeedback(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.coral : AppColors.teal,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  bool _isFlagEnabled(AdminProvider admin, String key, bool fallback) {
    for (final f in admin.featureFlags) {
      if (f.key == key) return f.isEnabled;
    }
    return fallback;
  }

  String _currentSettingValue(
    AdminProvider admin,
    String key,
    String defaultValue,
  ) {
    for (final s in admin.settingsList) {
      if (s.key == key) return s.value;
    }
    return defaultValue;
  }

  void _toggleFlagSpec(
    BuildContext context,
    AdminProvider admin,
    _FlagControlSpec spec,
    bool isAr,
  ) {
    final existingIdx = admin.featureFlags.indexWhere((f) => f.key == spec.key);
    final nextVal = !_isFlagEnabled(admin, spec.key, spec.defaultEnabled);
    if (existingIdx != -1) {
      admin.toggleFeatureFlag(spec.key);
    } else {
      admin.addFeatureFlag(
        AdminFeatureFlag(
          key: spec.key,
          nameAr: spec.nameAr,
          nameEn: spec.nameEn,
          descriptionAr: spec.descAr,
          descriptionEn: spec.descEn,
          category: spec.flagCategory,
          isEnabled: nextVal,
          rolloutPct: nextVal ? 100 : 0,
          environment: admin.activeEnvironment,
          updatedAt: isAr ? 'الآن' : 'Just now',
        ),
      );
    }
    _showFeedback(
      context,
      isAr
          ? '${spec.nameAr}: ${nextVal ? "تم التفعيل" : "تم الإيقاف"}'
          : '${spec.nameEn}: ${nextVal ? "Enabled" : "Disabled"}',
    );
  }

  void _toggleMaintenanceMode(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    final idx =
        admin.featureFlags.indexWhere((f) => f.key == 'maintenance_mode');
    final nextVal = !admin.isMaintenanceMode;
    if (idx != -1) {
      admin.toggleFeatureFlag('maintenance_mode');
    } else {
      admin.addFeatureFlag(
        AdminFeatureFlag(
          key: 'maintenance_mode',
          nameAr: 'وضع الصيانة العام',
          nameEn: 'Global Maintenance Mode',
          descriptionAr:
              'يوقف إنشاء الطلبات الجديدة مؤقتاً أثناء الصيانة الطارئة مع إبقاء التتبع.',
          descriptionEn:
              'Emergency kill-switch pausing new orders while keeping active tracking live.',
          category: 'infra',
          isEnabled: nextVal,
          rolloutPct: nextVal ? 100 : 0,
          environment: admin.activeEnvironment,
          isKillSwitch: true,
          updatedAt: isAr ? 'الآن' : 'Just now',
        ),
      );
    }
    _showFeedback(
      context,
      isAr
          ? (nextVal
              ? 'تم تفعيل وضع الصيانة العام للتطبيق'
              : 'تم إيقاف وضع الصيانة وعودة التطبيق للعمل')
          : (nextVal
              ? 'Global Maintenance Mode enabled'
              : 'Maintenance Mode disabled — app is live'),
      isError: nextVal,
    );
  }

  Future<void> _upsertSetting(
    BuildContext context,
    AdminProvider admin, {
    required String key,
    required String value,
    required String nameAr,
    required String nameEn,
    required String unitAr,
    required String unitEn,
    required String descAr,
    required String descEn,
    required String category,
    required bool isAr,
    String? customFeedbackAr,
    String? customFeedbackEn,
  }) async {
    final prevErr = admin.lastError;
    final exists = admin.settingsList.any((s) => s.key == key);
    if (exists) {
      admin.updateSetting(key, value);
    } else {
      admin.addSystemSetting(
        AdminSystemSetting(
          key: key,
          nameAr: nameAr,
          nameEn: nameEn,
          value: value,
          unitAr: unitAr,
          unitEn: unitEn,
          descriptionAr: descAr,
          descriptionEn: descEn,
          category: category,
        ),
      );
    }
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (!context.mounted) return;
    final err = admin.lastError;
    if (err != null && err != prevErr) {
      _showFeedback(context, err, isError: true);
      return;
    }
    final unitSuffix = isAr
        ? (unitAr.isEmpty ? '' : ' $unitAr')
        : (unitEn.isEmpty ? '' : ' $unitEn');
    _showFeedback(
      context,
      isAr
          ? (customFeedbackAr ?? 'تم حفظ $nameAr: $value$unitSuffix')
          : (customFeedbackEn ?? 'Saved $nameEn: $value$unitSuffix'),
    );
  }

  Future<void> _saveParamSpec(
    BuildContext context,
    AdminProvider admin,
    _ParamControlSpec spec,
    bool isAr,
  ) async {
    final raw = _paramCtrls[spec.key]?.text.trim() ?? '';
    if (raw.isEmpty) {
      _showFeedback(
        context,
        isAr
            ? 'يرجى إدخال قيمة صالحة لـ ${spec.nameAr}'
            : 'Please enter a valid value for ${spec.nameEn}',
        isError: true,
      );
      return;
    }
    if (spec.isNumeric) {
      final parsed = double.tryParse(raw);
      if (parsed == null || parsed < 0) {
        _showFeedback(
          context,
          isAr
              ? 'يرجى إدخال قيمة رقمية صحيحة لـ ${spec.nameAr}'
              : 'Please enter a valid positive number for ${spec.nameEn}',
          isError: true,
        );
        return;
      }
    }
    await _upsertSetting(
      context,
      admin,
      key: spec.key,
      value: raw,
      nameAr: spec.nameAr,
      nameEn: spec.nameEn,
      unitAr: spec.unitAr,
      unitEn: spec.unitEn,
      descAr: spec.descAr,
      descEn: spec.descEn,
      category: spec.settingCategory,
      isAr: isAr,
    );
  }

  Set<String> _activeCities(AdminProvider admin) {
    final csv = _currentSettingValue(
      admin,
      'active_saudi_cities',
      _defaultActiveCitiesCsv,
    );
    return csv
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
  }

  Future<void> _toggleSaudiCity(
    BuildContext context,
    AdminProvider admin,
    _SaudiCitySpec city,
    bool isAr,
  ) async {
    final current = _activeCities(admin);
    final bool enabling;
    if (current.contains(city.code)) {
      if (current.length <= 1) {
        _showFeedback(
          context,
          isAr
              ? 'يجب إبقاء مدينة سعودية واحدة نشطة على الأقل'
              : 'At least one Saudi city must remain active',
          isError: true,
        );
        return;
      }
      current.remove(city.code);
      enabling = false;
    } else {
      current.add(city.code);
      enabling = true;
    }
    await _upsertSetting(
      context,
      admin,
      key: 'active_saudi_cities',
      value: current.join(','),
      nameAr: 'المدن السعودية النشطة',
      nameEn: 'Active Saudi Cities',
      unitAr: 'مدن',
      unitEn: 'cities',
      descAr: 'المدن المفعّلة للرحلات والطرود والتوريد داخل المملكة',
      descEn: 'Saudi cities enabled for rides, parcels, and worksite supply',
      category: 'geo',
      isAr: isAr,
      customFeedbackAr: enabling
          ? 'تم تفعيل مدينة ${city.nameAr} (${current.length} مدن نشطة)'
          : 'تم إيقاف مدينة ${city.nameAr} (${current.length} مدن نشطة)',
      customFeedbackEn: enabling
          ? 'Enabled ${city.nameEn} (${current.length} active cities)'
          : 'Paused ${city.nameEn} (${current.length} active cities)',
    );
  }

  // ── Search Matching Helpers ──
  bool _matchesQuery(List<String> fields) {
    if (_globalSearch.isEmpty) return true;
    final q = _globalSearch.toLowerCase();
    for (final f in fields) {
      if (f.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  bool _flagMatches(_FlagControlSpec spec) => _matchesQuery([
        spec.key,
        spec.nameAr,
        spec.nameEn,
        spec.descAr,
        spec.descEn,
      ]);

  bool _paramMatches(_ParamControlSpec spec) => _matchesQuery([
        spec.key,
        spec.nameAr,
        spec.nameEn,
        spec.descAr,
        spec.descEn,
      ]);

  bool _categoryVisible(_SettingsCategory cat) =>
      _selectedCategory == _SettingsCategory.all || _selectedCategory == cat;

  String _categoryLabel(_SettingsCategory cat, bool isAr) {
    switch (cat) {
      case _SettingsCategory.all:
        return isAr ? 'الكل' : 'All';
      case _SettingsCategory.system:
        return isAr ? 'النظام' : 'System';
      case _SettingsCategory.services:
        return isAr ? 'الخدمات والميزات' : 'Services & Flags';
      case _SettingsCategory.pricing:
        return isAr ? 'التسعير والمالية' : 'Pricing & Finance';
      case _SettingsCategory.safety:
        return isAr ? 'الأمان والتوثيق' : 'Safety & KYC';
      case _SettingsCategory.notifications:
        return isAr ? 'الإشعارات والإعلانات' : 'Notifications';
      case _SettingsCategory.regional:
        return isAr ? 'النطاق والخرائط' : 'Regional & Maps';
      case _SettingsCategory.supportBackup:
        return isAr ? 'الدعم والنسخ الاحتياطي' : 'Support & Backup';
    }
  }

  IconData _categoryIcon(_SettingsCategory cat) {
    switch (cat) {
      case _SettingsCategory.all:
        return Icons.dashboard_customize_rounded;
      case _SettingsCategory.system:
        return Icons.power_settings_new_rounded;
      case _SettingsCategory.services:
        return Icons.toggle_on_rounded;
      case _SettingsCategory.pricing:
        return Icons.payments_rounded;
      case _SettingsCategory.safety:
        return Icons.verified_user_rounded;
      case _SettingsCategory.notifications:
        return Icons.campaign_rounded;
      case _SettingsCategory.regional:
        return Icons.public_rounded;
      case _SettingsCategory.supportBackup:
        return Icons.backup_rounded;
    }
  }

  String _severityLabel(String sev, bool isAr) {
    switch (sev) {
      case 'warning':
        return isAr ? 'تنبيه' : 'WARNING';
      case 'urgent':
        return isAr ? 'عاجل' : 'URGENT';
      default:
        return isAr ? 'معلومات' : 'INFO';
    }
  }

  Color _severityColor(String sev) {
    switch (sev) {
      case 'warning':
        return AppColors.gold;
      case 'urgent':
        return AppColors.coral;
      default:
        return AppColors.info;
    }
  }

  String _envLabel(String env, bool isAr) {
    switch (env) {
      case 'staging':
        return isAr ? 'تجريبية (Staging)' : 'Staging';
      case 'development':
        return isAr ? 'تطوير (Dev)' : 'Development';
      default:
        return isAr ? 'إنتاج حي (Production)' : 'Production';
    }
  }

  Color _envColor(String env) {
    switch (env) {
      case 'staging':
        return AppColors.gold;
      case 'development':
        return AppColors.info;
      default:
        return AdminThemeTokens.saudiEmerald;
    }
  }

  String _launchModeLabel(String mode, bool isAr) {
    switch (mode) {
      case 'pre-launch':
        return isAr ? 'ما قبل الإطلاق (Pre-Launch)' : 'Pre-Launch';
      case 'beta':
        return isAr ? 'تجريبي (Beta)' : 'Beta';
      default:
        return isAr ? 'إطلاق حي (Live)' : 'Live';
    }
  }

  // ── Dialogs: Export Preview, Import JSON, Safe Reset, Edit/Add Setting ──
  void _openExportJsonDialog(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    final jsonStr = admin.exportPlatformConfigJson();
    Clipboard.setData(ClipboardData(text: jsonStr));
    _showFeedback(
      context,
      isAr
          ? 'تم نسخ ملف تكوين المنصة JSON إلى الحافظة'
          : 'Platform config JSON copied to clipboard',
    );
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Text(
            isAr ? 'تصدير تكوين المنصة (JSON)' : 'Export Platform Config (JSON)',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 380),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  jsonStr,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: t.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إغلاق' : 'Close'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminThemeTokens.saudiEmerald,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(isAr ? 'نسخ مجدداً' : 'Copy Again'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: jsonStr));
                _showFeedback(
                  context,
                  isAr ? 'تم النسخ إلى الحافظة' : 'Copied to clipboard',
                );
              },
            ),
          ],
        );
      },
    );
  }

  void _openImportJsonDialog(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    final jsonCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Text(
            isAr ? 'استيراد تكوين المنصة (JSON)' : 'Import Platform Config (JSON)',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'الصق لقطة تكوين JSON صالحة لاستعادة الإعدادات وأعلام الميزات وشريط البث فوراً.'
                        : 'Paste a valid JSON config snapshot to restore settings, feature flags, and banner.',
                    style: TextStyle(color: t.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      icon: const Icon(Icons.content_paste_rounded, size: 16),
                      label: Text(
                        isAr ? 'لصق من الحافظة' : 'Paste from Clipboard',
                      ),
                      onPressed: () async {
                        final data =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          jsonCtrl.text = data!.text!;
                        }
                      },
                    ),
                  ),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 8,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: t.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: '{"schemaVersion": "2.4.0", ...}',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.upload_file_rounded, size: 17),
              label: Text(isAr ? 'تطبيق التكوين' : 'Apply Config'),
              onPressed: () {
                final raw = jsonCtrl.text.trim();
                final ok =
                    raw.isNotEmpty && admin.importPlatformConfigJson(raw);
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (ok) {
                  setState(() => _seedControllers(admin));
                  _showFeedback(
                    context,
                    isAr
                        ? 'تم استيراد وتطبيق تكوين المنصة بنجاح'
                        : 'Platform config imported and applied',
                  );
                } else {
                  _showFeedback(
                    context,
                    isAr
                        ? 'فشل الاستيراد: تنسيق JSON غير صالح'
                        : 'Import failed: invalid JSON format',
                    isError: true,
                  );
                }
              },
            ),
          ],
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) => jsonCtrl.dispose());
    });
  }

  void _confirmSafeResetDialog(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.coral),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'استعادة الإعدادات الافتراضية للإنتاج السعودي'
                      : 'Reset to Saudi Production Defaults',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              isAr
                  ? 'سيتم إعادة ضبط جميع أعلام الميزات ومعاملات التسعير والبيئة (Production) وشريط الإعلانات إلى القيم الافتراضية الآمنة المعتمدة للمملكة العربية السعودية. هل تريد المتابعة؟'
                  : 'This restores all feature flags, pricing thresholds, environment (Production), and broadcast banner to safe Saudi production defaults. Continue?',
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                admin.resetPlatformToDefaults();
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                setState(() => _seedControllers(admin));
                _showFeedback(
                  context,
                  isAr
                      ? 'تمت استعادة الإعدادات الافتراضية الآمنة بنجاح'
                      : 'Restored Saudi production defaults successfully',
                );
              },
              child: Text(isAr ? 'تأكيد الاستعادة' : 'Confirm Reset'),
            ),
          ],
        );
      },
    );
  }

  void _editSetting(
    BuildContext context,
    AdminSystemSetting setting,
    bool isAr,
  ) {
    final controller = TextEditingController(text: setting.value);
    final admin = context.read<AdminProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Text(
            isAr ? 'تعديل معامل التشغيل' : 'Edit Platform Parameter',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? setting.nameAr : setting.nameEn,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr ? setting.descriptionAr : setting.descriptionEn,
                  style: TextStyle(fontSize: 12, color: t.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    suffixText: isAr ? setting.unitAr : setting.unitEn,
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'رجوع' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final val = controller.text.trim();
                if (val.isEmpty) return;
                final prevErr = admin.lastError;
                admin.updateSetting(setting.key, val);
                if (_paramCtrls.containsKey(setting.key)) {
                  _paramCtrls[setting.key]!.text = val;
                }
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 200));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (err != null && err != prevErr) {
                  _showFeedback(context, err, isError: true);
                } else {
                  _showFeedback(
                    context,
                    isAr
                        ? 'تم تحديث ${setting.nameAr} إلى $val'
                        : 'Updated ${setting.nameEn} to $val',
                  );
                }
              },
              child: Text(isAr ? 'تأكيد' : 'Confirm'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    });
  }

  void _openAddSettingDialog(BuildContext context, bool isAr) {
    final admin = context.read<AdminProvider>();
    final keyCtrl = TextEditingController();
    final nameArCtrl = TextEditingController();
    final nameEnCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: isAr ? 'ر.س' : 'SAR');

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isAr ? 'إضافة معامل نظام جديد' : 'Add Custom System Setting',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: keyCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'المفتاح البرمجي (مثل: max_escrow_sar)'
                          : 'Key (e.g. max_escrow_sar)',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameArCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr ? 'الاسم بالعربية' : 'Arabic Name',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameEnCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr ? 'الاسم بالإنجليزية' : 'English Name',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: valCtrl,
                          style: TextStyle(color: t.textPrimary),
                          decoration: InputDecoration(
                            labelText: isAr ? 'القيمة' : 'Value',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          style: TextStyle(color: t.textPrimary),
                          decoration: InputDecoration(
                            labelText: isAr ? 'الوحدة' : 'Unit',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final k = keyCtrl.text.trim();
                if (k.isEmpty || valCtrl.text.trim().isEmpty) {
                  _showFeedback(
                    context,
                    isAr
                        ? 'يرجى إدخال المفتاح البرمجي والقيمة'
                        : 'Please enter both key and value',
                    isError: true,
                  );
                  return;
                }
                final prevErr = admin.lastError;
                admin.addSystemSetting(
                  AdminSystemSetting(
                    key: k,
                    nameAr: nameArCtrl.text.trim().isEmpty
                        ? k
                        : nameArCtrl.text.trim(),
                    nameEn: nameEnCtrl.text.trim().isEmpty
                        ? k
                        : nameEnCtrl.text.trim(),
                    value: valCtrl.text.trim(),
                    unitAr: unitCtrl.text.trim(),
                    unitEn: unitCtrl.text.trim(),
                    descriptionAr: 'معامل تحكم مضاف عبر الإعدادات الديناميكية',
                    descriptionEn:
                        'Dynamically provisioned configuration parameter',
                  ),
                );
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 200));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (err != null && err != prevErr) {
                  _showFeedback(context, err, isError: true);
                  return;
                }
                _showFeedback(
                  context,
                  isAr
                      ? 'تم حفظ المعامل الجديد بنجاح'
                      : 'New parameter saved & synced',
                );
              },
              child: Text(isAr ? 'حفظ المعامل' : 'Save Parameter'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        keyCtrl.dispose();
        nameArCtrl.dispose();
        nameEnCtrl.dispose();
        valCtrl.dispose();
        unitCtrl.dispose();
      });
    });
  }

  // ── Reusable Responsive UI Building Blocks ──
  Widget _buildSectionHeader(
    AdminThemeTokens t, {
    required IconData icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: t.isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 19),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildFlagGrid(
    BuildContext context,
    AdminProvider admin,
    AdminThemeTokens t,
    bool isAr,
    List<_FlagControlSpec> specs, {
    int maxDesktopCols = 3,
  }) {
    if (specs.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1060
            ? maxDesktopCols
            : (w >= 600 ? (maxDesktopCols == 1 ? 1 : 2) : 1);
        final cardW = (w - (12 * (cols - 1))) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: specs.map((spec) {
            final enabled =
                _isFlagEnabled(admin, spec.key, spec.defaultEnabled);
            return SizedBox(
              width: cardW,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: enabled
                        ? spec.color.withValues(alpha: 0.45)
                        : t.border,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color:
                            spec.color.withValues(alpha: t.isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(spec.icon, color: spec.color, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? spec.nameAr : spec.nameEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAr ? spec.descAr : spec.descEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Switch(
                      value: enabled,
                      activeThumbColor: AdminThemeTokens.saudiEmerald,
                      onChanged: (_) =>
                          _toggleFlagSpec(context, admin, spec, isAr),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildParamGrid(
    BuildContext context,
    AdminProvider admin,
    AdminThemeTokens t,
    bool isAr,
    List<_ParamControlSpec> specs, {
    int maxDesktopCols = 3,
  }) {
    if (specs.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1020
            ? maxDesktopCols
            : (w >= 600 ? (maxDesktopCols == 1 ? 1 : 2) : 1);
        final cardW = (w - (12 * (cols - 1))) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: specs.map((spec) {
            final ctrl = _paramCtrls[spec.key]!;
            final unit = isAr ? spec.unitAr : spec.unitEn;
            return SizedBox(
              width: cardW,
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: spec.color
                                .withValues(alpha: t.isDark ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(spec.icon, color: spec.color, size: 17),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            isAr ? spec.nameAr : spec.nameEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr ? spec.descAr : spec.descEn,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 11.2,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            keyboardType: spec.isNumeric
                                ? const TextInputType.numberWithOptions(
                                    decimal: true,
                                  )
                                : TextInputType.text,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              suffixText: unit.isEmpty ? null : unit,
                              filled: true,
                              fillColor: t.surface,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: t.border),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AdminThemeTokens.saudiEmerald,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(56, 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () =>
                              _saveParamSpec(context, admin, spec, isAr),
                          child: Text(
                            isAr ? 'حفظ' : 'Save',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildPillBadge(
    AdminThemeTokens t, {
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: t.isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    if (!_controllersSeeded) {
      _seedControllers(admin);
    }

    final banner = admin.broadcastBanner;
    final isMaint = admin.isMaintenanceMode;
    final normSeverity = AdminBroadcastBanner.normalizeSeverity(banner.severity);
    final sevColor = _severityColor(normSeverity);
    final envColor = _envColor(admin.activeEnvironment);
    final activeCities = _activeCities(admin);
    final currentLaunchMode =
        _currentSettingValue(admin, 'launch_mode', 'live');

    // Filtered control lists per section
    final filteredSystemFlags = _systemFlags.where(_flagMatches).toList();
    final showMinVersion = _paramMatches(_minAppVersionSpec);
    final showSystemSection = _categoryVisible(_SettingsCategory.system) &&
        (_globalSearch.isEmpty ||
            filteredSystemFlags.isNotEmpty ||
            showMinVersion ||
            _matchesQuery([
              'maintenance',
              'صيانة',
              'environment',
              'بيئة',
              'production',
              'staging',
              'النظام',
            ]));

    final filteredServiceFlags = _serviceFlags.where(_flagMatches).toList();
    final showServicesSection = _categoryVisible(_SettingsCategory.services) &&
        filteredServiceFlags.isNotEmpty;

    final filteredPricingSpecs = _pricingSpecs.where(_paramMatches).toList();
    final showPricingSection = _categoryVisible(_SettingsCategory.pricing) &&
        filteredPricingSpecs.isNotEmpty;

    final filteredSafetyFlags = _safetyFlags.where(_flagMatches).toList();
    final filteredSafetyParams = _safetyParams.where(_paramMatches).toList();
    final showSafetySection = _categoryVisible(_SettingsCategory.safety) &&
        (filteredSafetyFlags.isNotEmpty || filteredSafetyParams.isNotEmpty);

    final filteredNotifFlags = _notificationFlags.where(_flagMatches).toList();
    final showBannerEditor = _globalSearch.isEmpty ||
        _matchesQuery([
          'banner',
          'broadcast',
          'announcement',
          'شريط',
          'إعلان',
          'بث',
          banner.messageAr,
          banner.messageEn,
        ]);
    final showNotificationsSection =
        _categoryVisible(_SettingsCategory.notifications) &&
            (filteredNotifFlags.isNotEmpty || showBannerEditor);

    final filteredRegionalParams =
        _regionalParams.where(_paramMatches).toList();
    final showCitiesSelector = _globalSearch.isEmpty ||
        _matchesQuery([
          'city',
          'cities',
          'saudi',
          'مدن',
          'الرياض',
          'جدة',
          'الدمام',
          'مكة',
          'المدينة',
          'خرائط',
          ..._saudiCities.expand((c) => [c.nameAr, c.nameEn]),
        ]);
    final showRegionalSection = _categoryVisible(_SettingsCategory.regional) &&
        (filteredRegionalParams.isNotEmpty || showCitiesSelector);

    final filteredSupportParams = _supportParams.where(_paramMatches).toList();
    final showLaunchMode = _globalSearch.isEmpty ||
        _matchesQuery([
          'launch',
          'pre-launch',
          'beta',
          'live',
          'إطلاق',
          'تجريبي',
        ]);
    final showSupportSection =
        _categoryVisible(_SettingsCategory.supportBackup) &&
            (filteredSupportParams.isNotEmpty || showLaunchMode);

    final showBackupSection =
        _categoryVisible(_SettingsCategory.supportBackup) &&
            (_globalSearch.isEmpty ||
                _matchesQuery([
                  'backup',
                  'json',
                  'export',
                  'import',
                  'reset',
                  'نسخ',
                  'تصدير',
                  'استيراد',
                  'استعادة',
                ]));

    final filteredTableSettings = admin.settingsList.where((s) {
      final q = (_paramSearch.isNotEmpty ? _paramSearch : _globalSearch)
          .toLowerCase();
      if (q.isEmpty) return true;
      return s.key.toLowerCase().contains(q) ||
          s.nameAr.toLowerCase().contains(q) ||
          s.nameEn.toLowerCase().contains(q) ||
          s.descriptionAr.toLowerCase().contains(q) ||
          s.descriptionEn.toLowerCase().contains(q);
    }).toList();

    final showAdvancedTable =
        (_selectedCategory == _SettingsCategory.all ||
                _selectedCategory == _SettingsCategory.supportBackup) &&
            (_globalSearch.isEmpty || filteredTableSettings.isNotEmpty);

    final anySectionVisible = showSystemSection ||
        showServicesSection ||
        showPricingSection ||
        showSafetySection ||
        showNotificationsSection ||
        showRegionalSection ||
        showSupportSection ||
        showBackupSection ||
        showAdvancedTable;

    final activeServicesCount = _serviceFlags
        .where((s) => _isFlagEnabled(admin, s.key, s.defaultEnabled))
        .length;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ═══════════════════════════════════════════════════════════════
          // TOP MASTER HEADER + QUICK SEARCH + CATEGORY FILTER PILLS
          // ═══════════════════════════════════════════════════════════════
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isMaint
                  ? AppColors.coral.withValues(alpha: t.isDark ? 0.18 : 0.08)
                  : t.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isMaint ? AppColors.coral : t.border,
                width: isMaint ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 660),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: (isMaint
                                      ? AppColors.coral
                                      : AdminThemeTokens.saudiEmerald)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isMaint
                                  ? Icons.construction_rounded
                                  : Icons.tune_rounded,
                              color: isMaint
                                  ? AppColors.coral
                                  : AdminThemeTokens.saudiEmerald,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? 'مركز التحكم الشامل لتطبيق رفيقك (السعودية)'
                                      : 'RAFEEQAK KSA Enterprise Master Control Center',
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isAr
                                      ? 'تحكم مركزي بـ 8 محاور تشغيلية: النظام، الخدمات، التسعير، الأمان KYC، البث، المدن، الدعم، والنسخ الاحتياطي'
                                      : '8-Category master control: System, Services, SAR Pricing, KYC Safety, Broadcast, KSA Cities, Support & Backup',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildPillBadge(
                          t,
                          label: _envLabel(admin.activeEnvironment, isAr),
                          color: envColor,
                          icon: Icons.cloud_done_rounded,
                        ),
                        _buildPillBadge(
                          t,
                          label: isAr
                              ? '$activeServicesCount / ${_serviceFlags.length} خدمة نشطة'
                              : '$activeServicesCount / ${_serviceFlags.length} Services',
                          color: t.accentSaudiEmerald,
                          icon: Icons.check_circle_outline_rounded,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Quick-Search Bar
                TextField(
                  controller: _globalSearchCtrl,
                  onChanged: (v) => setState(() => _globalSearch = v.trim()),
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: t.textSecondary,
                      size: 20,
                    ),
                    suffixIcon: _globalSearch.isNotEmpty
                        ? IconButton(
                            tooltip: isAr ? 'مسح البحث' : 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _globalSearchCtrl.clear();
                              setState(() => _globalSearch = '');
                            },
                          )
                        : null,
                    hintText: isAr
                        ? 'بحث سريع في جميع الإعدادات (مثل: عمولة، صيانة، KYC، الرياض، JSON)...'
                        : 'Quick-search all settings (e.g. commission, maintenance, KYC, Riyadh, JSON)...',
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Category Filter Pills (single crisp horizontal row, zero overflow)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _SettingsCategory.values.map((cat) {
                      final selected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          avatar: Icon(
                            _categoryIcon(cat),
                            size: 16,
                            color: selected
                                ? (t.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : Colors.white)
                                : t.textSecondary,
                          ),
                          label: Text(_categoryLabel(cat, isAr)),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: t.isDark
                              ? AdminThemeTokens.warmGold
                              : AdminThemeTokens.deepNavy,
                          backgroundColor: t.surfaceAlt,
                          side: BorderSide(
                            color: selected
                                ? (t.isDark
                                    ? AdminThemeTokens.warmGold
                                    : AdminThemeTokens.deepNavy)
                                : t.border,
                          ),
                          labelStyle: TextStyle(
                            color: selected
                                ? (t.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : Colors.white)
                                : t.textPrimary,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (!anySectionVisible) ...[
            AdminSectionCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 40,
                      color: t.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isAr
                          ? 'لا توجد إعدادات مطابقة لـ "$_globalSearch"'
                          : 'No settings match "$_globalSearch"',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: Text(
                        isAr ? 'إظهار جميع الإعدادات' : 'Show all settings',
                      ),
                      onPressed: () {
                        _globalSearchCtrl.clear();
                        setState(() {
                          _globalSearch = '';
                          _selectedCategory = _SettingsCategory.all;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 1. SYSTEM & AVAILABILITY
          // ═══════════════════════════════════════════════════════════════
          if (showSystemSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.power_settings_new_rounded,
                    accentColor: isMaint
                        ? AppColors.coral
                        : AdminThemeTokens.saudiEmerald,
                    title: isAr
                        ? '1. النظام والتوافر وبيئة التشغيل'
                        : '1. System, Availability & Environment',
                    subtitle: isAr
                        ? 'وضع الصيانة الطارئ، التسجيل المفتوح، تتبع الزوار، بوابة التحديث الإجباري، وبيئة التشغيل'
                        : 'Maintenance kill-switch, open registration, guest /track/, force update gate & environment',
                    trailing: _buildPillBadge(
                      t,
                      label: _envLabel(admin.activeEnvironment, isAr),
                      color: envColor,
                      icon: Icons.dns_rounded,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Maintenance Mode Banner Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isMaint
                          ? AppColors.coral
                              .withValues(alpha: t.isDark ? 0.2 : 0.1)
                          : t.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isMaint ? AppColors.coral : t.border,
                        width: isMaint ? 1.4 : 1,
                      ),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isMaint
                                    ? Icons.warning_rounded
                                    : Icons.check_circle_rounded,
                                color: isMaint
                                    ? AppColors.coral
                                    : AdminThemeTokens.saudiEmerald,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'وضع الصيانة العام (Kill-Switch)'
                                          : 'Global Maintenance Mode (Kill-Switch)',
                                      style: TextStyle(
                                        color: isMaint
                                            ? AppColors.coral
                                            : t.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isMaint
                                          ? (isAr
                                              ? 'التطبيق في وضع الصيانة الآن — تم إيقاف إنشاء الطلبات الجديدة مؤقتاً'
                                              : 'App is in Maintenance Mode — new orders are paused globally')
                                          : (isAr
                                              ? 'جميع الأنظمة تعمل بشكل طبيعي واستقبال الطلبات مفتوح'
                                              : 'All systems operational — accepting new rides, parcels & supply'),
                                      style: TextStyle(
                                        color: isMaint
                                            ? AppColors.coral
                                            : t.textSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: isMaint,
                          activeThumbColor: AppColors.coral,
                          onChanged: (_) =>
                              _toggleMaintenanceMode(context, admin, isAr),
                        ),
                      ],
                    ),
                  ),
                  if (filteredSystemFlags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildFlagGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredSystemFlags,
                    ),
                  ],
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 680;
                      final envCard = Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.cloud_queue_rounded,
                                  color: envColor,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'بيئة التشغيل النشطة (Environment)'
                                        : 'Active Environment',
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final env in [
                                  'production',
                                  'staging',
                                  'development',
                                ])
                                  ChoiceChip(
                                    label: Text(_envLabel(env, isAr)),
                                    selected: admin.activeEnvironment == env,
                                    selectedColor: _envColor(env)
                                        .withValues(alpha: 0.2),
                                    side: BorderSide(
                                      color: admin.activeEnvironment == env
                                          ? _envColor(env)
                                          : t.border,
                                    ),
                                    labelStyle: TextStyle(
                                      color: admin.activeEnvironment == env
                                          ? _envColor(env)
                                          : t.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                    ),
                                    onSelected: (_) {
                                      admin.setEnvironment(env);
                                      _showFeedback(
                                        context,
                                        isAr
                                            ? 'تم تحويل البيئة إلى: ${_envLabel(env, true)}'
                                            : 'Switched environment to ${_envLabel(env, false)}',
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );

                      if (!showMinVersion) return envCard;
                      final minVerWidget = _buildParamGrid(
                        context,
                        admin,
                        t,
                        isAr,
                        [_minAppVersionSpec],
                        maxDesktopCols: 1,
                      );
                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: minVerWidget),
                            const SizedBox(width: 12),
                            Expanded(child: envCard),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          minVerWidget,
                          const SizedBox(height: 12),
                          envCard,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 2. CORE SERVICES & FEATURE FLAGS (10 MODULES)
          // ═══════════════════════════════════════════════════════════════
          if (showServicesSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.toggle_on_rounded,
                    accentColor: AdminThemeTokens.saudiEmerald,
                    title: isAr
                        ? '2. الخدمات الأساسية وأعلام الميزات (Feature Flags)'
                        : '2. Core Services & Feature Flags',
                    subtitle: isAr
                        ? 'تفعيل أو إيقاف فوري للوحدات الأساسية والمصادقة والمزايا الذكية مع تسجيل تلقائي في سجل التدقيق'
                        : 'Instant toggle switches for core modules, auth methods, and smart layers with audit trail',
                    trailing: _buildPillBadge(
                      t,
                      label: isAr
                          ? '$activeServicesCount / ${_serviceFlags.length} مفعّلة'
                          : '$activeServicesCount / ${_serviceFlags.length} Active',
                      color: t.accentSaudiEmerald,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildFlagGrid(
                    context,
                    admin,
                    t,
                    isAr,
                    filteredServiceFlags,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 3. PRICING, COMMISSION & FINANCIAL LIMITS (SAR)
          // ═══════════════════════════════════════════════════════════════
          if (showPricingSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.payments_rounded,
                    accentColor: AppColors.gold,
                    title: isAr
                        ? '3. التسعير والعمولات والحدود المالية (ر.س)'
                        : '3. Pricing, Commission & Financial Limits (SAR)',
                    subtitle: isAr
                        ? 'إدارة عمولات المنصة، سقوف أسعار المقاعد، رسوم الطرود والتوريد، وحدود المحفظة والسحب'
                        : 'Configure commission rates, seat fare bounds, parcel & worksite fees, and wallet limits',
                    trailing: _buildPillBadge(
                      t,
                      label: isAr ? 'العملة: ر.س (SAR)' : 'Currency: SAR',
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildParamGrid(
                    context,
                    admin,
                    t,
                    isAr,
                    filteredPricingSpecs,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 4. SAFETY, TRUST & KYC POLICIES
          // ═══════════════════════════════════════════════════════════════
          if (showSafetySection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.verified_user_rounded,
                    accentColor: AppColors.navy,
                    title: isAr
                        ? '4. الأمان والثقة وسياسات التوثيق (KYC)'
                        : '4. Safety, Trust & KYC Policies',
                    subtitle: isAr
                        ? 'قواعد التوثيق اليدوي الصارم للسائقين، الهوية الوطنية/الإقامة، أكواد الاستلام، وحدود الإيقاف والطوارئ 911'
                        : 'Strict manual driver KYC, 10-digit National ID/Iqama, dual OTP/QR handover, strikes & 911 SOS',
                    trailing: _buildPillBadge(
                      t,
                      label: isAr ? 'حماية مشددة' : 'Strict Compliance',
                      color: t.accentSaudiEmerald,
                      icon: Icons.shield_rounded,
                    ),
                  ),
                  if (filteredSafetyFlags.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildFlagGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredSafetyFlags,
                      maxDesktopCols: 2,
                    ),
                  ],
                  if (filteredSafetyParams.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildParamGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredSafetyParams,
                      maxDesktopCols: 2,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 5. NOTIFICATIONS & GLOBAL IN-APP BROADCAST
          // ═══════════════════════════════════════════════════════════════
          if (showNotificationsSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.campaign_rounded,
                    accentColor: AppColors.info,
                    title: isAr
                        ? '5. الإشعارات وشريط الإعلان العام داخل التطبيق'
                        : '5. Notifications & Global In-App Broadcast',
                    subtitle: isAr
                        ? 'التحكم بقنوات الإشعارات الفورية والبريد مع إدارة شريط البث المباشر بالعربية والإنجليزية'
                        : 'Manage push, admin alerts, outbound email queue, and the live in-app broadcast banner',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          banner.isEnabled
                              ? (isAr ? 'الشريط مفعّل' : 'Banner Live')
                              : (isAr ? 'الشريط مخفي' : 'Banner Hidden'),
                          style: TextStyle(
                            color: banner.isEnabled
                                ? t.accentTeal
                                : t.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Switch(
                          value: banner.isEnabled,
                          activeThumbColor: AdminThemeTokens.saudiEmerald,
                          onChanged: (v) {
                            admin.updateBroadcastBanner(
                              banner.copyWith(
                                isEnabled: v,
                                messageAr: _bannerArCtrl.text.trim(),
                                messageEn: _bannerEnCtrl.text.trim(),
                              ),
                            );
                            _showFeedback(
                              context,
                              isAr
                                  ? (v
                                      ? 'تم تفعيل شريط الإعلان العام'
                                      : 'تم إخفاء شريط الإعلان العام')
                                  : (v
                                      ? 'Announcement banner enabled'
                                      : 'Announcement banner hidden'),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (filteredNotifFlags.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildFlagGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredNotifFlags,
                    ),
                  ],
                  if (showBannerEditor) ...[
                    const SizedBox(height: 14),
                    // Live Preview Strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color:
                            sevColor.withValues(alpha: t.isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: sevColor.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.campaign_rounded,
                            color: sevColor,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isAr
                                  ? (_bannerArCtrl.text.trim().isEmpty
                                      ? 'معاينة حية لشريط الإعلان العام داخل تطبيق رفيقك...'
                                      : _bannerArCtrl.text.trim())
                                  : (_bannerEnCtrl.text.trim().isEmpty
                                      ? 'Live preview of the in-app announcement banner...'
                                      : _bannerEnCtrl.text.trim()),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 680;
                        final arField = TextField(
                          controller: _bannerArCtrl,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(color: t.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: isAr
                                ? 'رسالة الإعلان بالعربية'
                                : 'Arabic Announcement Message',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                        );
                        final enField = TextField(
                          controller: _bannerEnCtrl,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(color: t.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: isAr
                                ? 'رسالة الإعلان بالإنجليزية'
                                : 'English Announcement Message',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                        );
                        if (isWide) {
                          return Row(
                            children: [
                              Expanded(child: arField),
                              const SizedBox(width: 12),
                              Expanded(child: enField),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            arField,
                            const SizedBox(height: 10),
                            enField,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final sev in ['info', 'warning', 'urgent'])
                          Builder(
                            builder: (_) {
                              final isSelected = normSeverity == sev;
                              return ChoiceChip(
                                label: Text(_severityLabel(sev, isAr)),
                                selected: isSelected,
                                selectedColor: t.isDark
                                    ? AdminThemeTokens.warmGold
                                    : AdminThemeTokens.deepNavy,
                                backgroundColor: t.surfaceAlt,
                                checkmarkColor: t.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : AdminThemeTokens.warmGold,
                                side: BorderSide(
                                  color: isSelected
                                      ? (t.isDark
                                          ? AdminThemeTokens.warmGold
                                          : AdminThemeTokens.deepNavy)
                                      : t.border,
                                ),
                                labelStyle: TextStyle(
                                  color: isSelected
                                      ? (t.isDark
                                          ? AdminThemeTokens.deepNavy
                                          : Colors.white)
                                      : t.textPrimary,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  fontSize: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                onSelected: (_) {
                                  admin.updateBroadcastBanner(
                                    banner.copyWith(
                                      severity:
                                          AdminBroadcastBanner.normalizeSeverity(
                                        sev,
                                      ),
                                      messageAr: _bannerArCtrl.text.trim(),
                                      messageEn: _bannerEnCtrl.text.trim(),
                                    ),
                                  );
                                  _showFeedback(
                                    context,
                                    isAr
                                        ? 'تم تحديث مستوى الإعلان إلى: ${_severityLabel(sev, true)}'
                                        : 'Banner severity set to ${sev.toUpperCase()}',
                                  );
                                },
                              );
                            },
                          ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.isDark
                                ? AdminThemeTokens.warmGold
                                : AdminThemeTokens.deepNavy,
                            foregroundColor: t.isDark
                                ? AdminThemeTokens.deepNavy
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.campaign_rounded, size: 17),
                          label: Text(
                            isAr ? 'بث وتحديث النص' : 'Push Live Banner',
                          ),
                          onPressed: () async {
                            final prevErr = admin.lastError;
                            admin.updateBroadcastBanner(
                              banner.copyWith(
                                isEnabled: true,
                                severity: normSeverity,
                                messageAr: _bannerArCtrl.text.trim(),
                                messageEn: _bannerEnCtrl.text.trim(),
                              ),
                            );
                            if (!admin.canSwitchRoleLocally) {
                              await Future<void>.delayed(
                                const Duration(milliseconds: 200),
                              );
                            }
                            if (!context.mounted) return;
                            final err = admin.lastError;
                            if (err != null && err != prevErr) {
                              _showFeedback(context, err, isError: true);
                              return;
                            }
                            _showFeedback(
                              context,
                              isAr
                                  ? 'تم تفعيل شريط البث على التطبيق مباشرة'
                                  : 'Live banner pushed to client app',
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 6. REGIONAL & COVERAGE (SAUDI ARABIA)
          // ═══════════════════════════════════════════════════════════════
          if (showRegionalSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.public_rounded,
                    accentColor: AppColors.teal,
                    title: isAr
                        ? '6. النطاق الجغرافي والخرائط والمدن السعودية'
                        : '6. Regional Coverage, Maps & Saudi Cities',
                    subtitle: isAr
                        ? 'الدولة الافتراضية (SA)، العملة (SAR)، مركز الخريطة (الرياض)، نطاق البحث، والمدن المفعّلة'
                        : 'Default country (SA), SAR currency, Riyadh map center, search radius & active Saudi cities',
                    trailing: _buildPillBadge(
                      t,
                      label: isAr
                          ? '${activeCities.length} / ${_saudiCities.length} مدينة نشطة'
                          : '${activeCities.length} / ${_saudiCities.length} Cities',
                      color: t.accentTeal,
                      icon: Icons.location_city_rounded,
                    ),
                  ),
                  if (filteredRegionalParams.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildParamGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredRegionalParams,
                      maxDesktopCols: 2,
                    ),
                  ],
                  if (showCitiesSelector) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'المدن السعودية المفعّلة في التطبيق'
                                : 'Active Saudi Cities Selector',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'اضغط على أي مدينة لتفعيلها أو إيقافها مؤقتاً ضمن نطاق التغطية'
                                : 'Tap any city to enable or pause coverage across RAFEEQAK KSA',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _saudiCities.map((city) {
                              final isActive = activeCities.contains(city.code);
                              return FilterChip(
                                label: Text(isAr ? city.nameAr : city.nameEn),
                                selected: isActive,
                                selectedColor: AdminThemeTokens.saudiEmerald
                                    .withValues(alpha: t.isDark ? 0.28 : 0.14),
                                checkmarkColor: t.accentSaudiEmerald,
                                backgroundColor: t.surface,
                                side: BorderSide(
                                  color: isActive
                                      ? AdminThemeTokens.saudiEmerald
                                      : t.border,
                                ),
                                labelStyle: TextStyle(
                                  color: isActive
                                      ? t.accentSaudiEmerald
                                      : t.textSecondary,
                                  fontWeight: isActive
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  fontSize: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                onSelected: (_) =>
                                    _toggleSaudiCity(context, admin, city, isAr),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 7. SUPPORT, BRANDING & LEGAL
          // ═══════════════════════════════════════════════════════════════
          if (showSupportSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.support_agent_rounded,
                    accentColor: AppColors.navy,
                    title: isAr
                        ? '7. الدعم الفني والهوية والروابط القانونية'
                        : '7. Support, Branding & Legal',
                    subtitle: isAr
                        ? 'قنوات الدعم الرسمية، روابط سياسة الخصوصية والشروط والأحكام، ووضع إطلاق التطبيق'
                        : 'Official support channels, privacy & terms URLs, and app launch mode selector',
                    trailing: _buildPillBadge(
                      t,
                      label: _launchModeLabel(currentLaunchMode, isAr),
                      color: currentLaunchMode == 'live'
                          ? t.accentSaudiEmerald
                          : AppColors.gold,
                      icon: Icons.rocket_launch_rounded,
                    ),
                  ),
                  if (filteredSupportParams.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildParamGrid(
                      context,
                      admin,
                      t,
                      isAr,
                      filteredSupportParams,
                      maxDesktopCols: 2,
                    ),
                  ],
                  if (showLaunchMode) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.border),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'وضع إطلاق المنصة (Launch Mode)'
                                    : 'Platform Launch Mode',
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAr
                                    ? 'يحدد شارة الإطلاق والقيود الأولية الظاهرة للمستخدمين'
                                    : 'Controls rollout badge and initial onboarding gates',
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final mode in ['pre-launch', 'beta', 'live'])
                                ChoiceChip(
                                  label: Text(_launchModeLabel(mode, isAr)),
                                  selected: currentLaunchMode == mode,
                                  selectedColor: t.isDark
                                      ? AdminThemeTokens.warmGold
                                      : AdminThemeTokens.deepNavy,
                                  backgroundColor: t.surface,
                                  side: BorderSide(
                                    color: currentLaunchMode == mode
                                        ? (t.isDark
                                            ? AdminThemeTokens.warmGold
                                            : AdminThemeTokens.deepNavy)
                                        : t.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color: currentLaunchMode == mode
                                        ? (t.isDark
                                            ? AdminThemeTokens.deepNavy
                                            : Colors.white)
                                        : t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) => _upsertSetting(
                                    context,
                                    admin,
                                    key: 'launch_mode',
                                    value: mode,
                                    nameAr: 'وضع إطلاق المنصة',
                                    nameEn: 'Launch Mode',
                                    unitAr: '',
                                    unitEn: '',
                                    descAr: 'وضع الإطلاق الحالي للتطبيق',
                                    descEn: 'Current rollout mode of the app',
                                    category: 'support',
                                    isAr: isAr,
                                    customFeedbackAr:
                                        'تم تحديث وضع الإطلاق إلى: ${_launchModeLabel(mode, true)}',
                                    customFeedbackEn:
                                        'Launch mode set to ${_launchModeLabel(mode, false)}',
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // 8. BACKUP, JSON EXPORT & SAFE RESET
          // ═══════════════════════════════════════════════════════════════
          if (showBackupSection) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionHeader(
                    t,
                    icon: Icons.backup_rounded,
                    accentColor: AppColors.coral,
                    title: isAr
                        ? '8. النسخ الاحتياطي وتصدير JSON والاستعادة الآمنة'
                        : '8. Backup, JSON Export & Safe Reset',
                    subtitle: isAr
                        ? 'تصدير فوري لكامل تكوين المنصة بصيغة JSON، استيراد لقطة محفوظة، أو استعادة القيم القياسية للإنتاج السعودي'
                        : '1-tap JSON config export, snapshot import dialog, and safe reset to Saudi production defaults',
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 920 ? 3 : (w >= 580 ? 2 : 1);
                      final cardW = (w - (12 * (cols - 1))) / cols;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          // 1. Export JSON
                          SizedBox(
                            width: cardW,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: t.surfaceAlt,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.download_rounded,
                                        color: AdminThemeTokens.saudiEmerald,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isAr
                                              ? 'نسخ / تصدير JSON'
                                              : 'Copy / Export JSON',
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAr
                                        ? 'نسخ كامل إعدادات المنصة وأعلام الميزات بضغطة واحدة مع معاينة JSON'
                                        : 'Copy full platform settings & flags in one tap with JSON preview',
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AdminThemeTokens.saudiEmerald,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(
                                        Icons.copy_all_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isAr ? 'تصدير ونسخ JSON' : 'Export JSON',
                                      ),
                                      onPressed: () => _openExportJsonDialog(
                                        context,
                                        admin,
                                        isAr,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // 2. Import JSON
                          SizedBox(
                            width: cardW,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: t.surfaceAlt,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.upload_file_rounded,
                                        color: AppColors.info,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isAr
                                              ? 'استيراد تكوين JSON'
                                              : 'Import JSON Config',
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAr
                                        ? 'استعادة لقطة إعدادات محفوظة سابقاً مع التحقق من صحة البنية'
                                        : 'Restore a saved JSON config snapshot with schema validation',
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      icon: const Icon(
                                        Icons.code_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isAr ? 'فتح نافذة الاستيراد' : 'Import JSON',
                                      ),
                                      onPressed: () => _openImportJsonDialog(
                                        context,
                                        admin,
                                        isAr,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // 3. Safe Reset
                          SizedBox(
                            width: cardW,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.coral
                                    .withValues(alpha: t.isDark ? 0.14 : 0.06),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.coral.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.restore_rounded,
                                        color: AppColors.coral,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isAr
                                              ? 'استعادة الافتراضي السعودي'
                                              : 'Saudi Production Defaults',
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAr
                                        ? 'إعادة ضبط آمنة لجميع الإعدادات إلى القيم القياسية للإنتاج السعودي'
                                        : 'Safely reset all overrides to baseline KSA production defaults',
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.coral,
                                        side: const BorderSide(
                                          color: AppColors.coral,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.restart_alt_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isAr ? 'استعادة الافتراضي' : 'Safe Reset',
                                      ),
                                      onPressed: () => _confirmSafeResetDialog(
                                        context,
                                        admin,
                                        isAr,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ═══════════════════════════════════════════════════════════════
          // DYNAMIC SYSTEM PARAMETERS TABLE (ALL RAW KEYS + CUSTOM ADD)
          // ═══════════════════════════════════════════════════════════════
          if (showAdvancedTable) ...[
            AdminSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        isAr
                            ? 'سجل معاملات التشغيل الديناميكية (${filteredTableSettings.length})'
                            : 'Dynamic Platform Parameters (${filteredTableSettings.length})',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: TextField(
                              controller: _paramSearchCtrl,
                              onChanged: (v) =>
                                  setState(() => _paramSearch = v.trim()),
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 12.5,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(
                                  Icons.filter_list_rounded,
                                  size: 17,
                                ),
                                hintText: isAr
                                    ? 'تصفية الجدول...'
                                    : 'Filter table...',
                                filled: true,
                                fillColor: t.surfaceAlt,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: t.border),
                                ),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: Text(
                              isAr ? 'إضافة معامل جديد' : 'Add Parameter',
                            ),
                            onPressed: () =>
                                _openAddSettingDialog(context, isAr),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AdminAdaptiveDataView<AdminSystemSetting>(
                    items: filteredTableSettings,
                    minTableWidth: 820,
                    columns: [
                      DataColumn(label: Text(isAr ? 'الإعداد' : 'Parameter')),
                      DataColumn(label: Text(isAr ? 'القيمة' : 'Value')),
                      DataColumn(label: Text(isAr ? 'الوصف' : 'Description')),
                      DataColumn(label: Text(isAr ? 'تعديل' : 'Edit')),
                    ],
                    buildRow: (setting) => DataRow(
                      cells: [
                        DataCell(
                          Text(
                            isAr ? setting.nameAr : setting.nameEn,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: t.surfaceMuted,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.border),
                            ),
                            child: Text(
                              '${setting.value} ${isAr ? setting.unitAr : setting.unitEn}'
                                  .trim(),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Text(
                              isAr
                                  ? setting.descriptionAr
                                  : setting.descriptionEn,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        DataCell(
                          IconButton(
                            tooltip: isAr ? 'تعديل' : 'Edit',
                            icon: Icon(
                              Icons.edit_outlined,
                              color: t.accentTeal,
                              size: 20,
                            ),
                            onPressed: () =>
                                _editSetting(context, setting, isAr),
                          ),
                        ),
                      ],
                    ),
                    buildMobileCard: (ctx, setting) => Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isAr ? setting.nameAr : setting.nameEn,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '${setting.value} ${isAr ? setting.unitAr : setting.unitEn}'
                                      .trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.accentTeal,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? setting.descriptionAr
                                : setting.descriptionEn,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () =>
                                  _editSetting(context, setting, isAr),
                              child: Text(isAr ? 'تعديل القيمة' : 'Edit'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
