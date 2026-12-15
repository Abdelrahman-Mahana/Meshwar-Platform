import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_embedded_google_map.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../data/api/api_endpoints.dart';
import '../../data/api/mashwar_api_client.dart';
import '../../data/mock_data.dart';
import '../../data/repositories/app_repositories.dart';
import '../../data/repositories/contracts/i_maps_repository.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../system/system_screens.dart';

/// 1. Legal Terms of Use, Saudi PDPL Privacy Policy & Regulatory Compliance Screen
class LegalComplianceScreen extends StatefulWidget {
  final int initialTabIndex;
  const LegalComplianceScreen({super.key, this.initialTabIndex = 0});

  @override
  State<LegalComplianceScreen> createState() => _LegalComplianceScreenState();
}

class _LegalComplianceScreenState extends State<LegalComplianceScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _warmGold = Color(0xFFF5A524);
  static const Color _warmGoldBright = Color(0xFFF7B928);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _darkCard = Color(0xFF13263E);
  static const Color _softBorder = Color(0xFFDCE4EE);

  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex == 1 ? 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider?>()?.isArabic ?? true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark ? _darkCanvas : _lightCanvas;
    final appBarBg = isDark ? const Color(0xFF0F1E33) : Colors.white;
    final primaryInk = isDark ? Colors.white : _deepNavy;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.10) : _softBorder;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: canvasColor,
        appBar: AppBar(
          backgroundColor: appBarBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          leading: Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: IconButton(
              tooltip: isAr ? 'رجوع' : 'Back',
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: primaryInk,
                size: 19,
              ),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MashwarPinIcon(size: 26, isLight: isDark),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    isAr ? 'الشروط والخصوصية' : 'Terms & Privacy',
                    maxLines: 1,
                    style: AppTypography.title(color: primaryInk).copyWith(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: borderColor),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: _buildSegmentedPillTabs(
                    isAr: isAr,
                    isDark: isDark,
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _selectedTab == 0
                        ? _buildTermsTab(isAr: isAr, isDark: isDark)
                        : _buildPrivacyTab(isAr: isAr, isDark: isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedPillTabs({
    required bool isAr,
    required bool isDark,
  }) {
    final trackBg = isDark ? const Color(0xFF0E1F35) : Colors.white;
    final trackBorder =
        isDark ? Colors.white.withValues(alpha: 0.10) : _softBorder;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: trackBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: _deepNavy.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegmentPill(
              key: const ValueKey('legal_terms_tab'),
              label: isAr ? 'شروط الاستخدام' : 'Terms of Use',
              icon: Icons.gavel_rounded,
              selected: _selectedTab == 0,
              isDark: isDark,
              onTap: () {
                if (_selectedTab != 0) {
                  setState(() => _selectedTab = 0);
                }
              },
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _buildSegmentPill(
              key: const ValueKey('legal_privacy_tab'),
              label: isAr ? 'سياسة الخصوصية' : 'Privacy Policy',
              icon: Icons.verified_user_outlined,
              selected: _selectedTab == 1,
              isDark: isDark,
              onTap: () {
                if (_selectedTab != 1) {
                  setState(() => _selectedTab = 1);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentPill({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFF1A3A5C) : _deepNavy;
    final inactiveFg =
        isDark ? Colors.white.withValues(alpha: 0.80) : _deepNavy;
    final accentColor = isDark ? _warmGoldBright : _warmGold;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _deepNavy.withValues(alpha: isDark ? 0.34 : 0.20),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 17,
                    color: selected ? Colors.white : inactiveFg,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppTypography.label(
                          color: selected ? Colors.white : inactiveFg,
                        ).copyWith(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 48 : 0,
                height: 3.5,
                decoration: BoxDecoration(
                  color: selected ? accentColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBanner({
    required bool isAr,
    required bool isDark,
    required IconData icon,
    required String badge,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: isDark
              ? const [Color(0xFF132A47), Color(0xFF0A2240)]
              : const [Color(0xFF0A2240), Color(0xFF13335A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _warmGold.withValues(alpha: 0.28),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: _deepNavy.withValues(alpha: isDark ? 0.35 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _warmGold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _warmGold.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(icon, color: _warmGoldBright, size: 21),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      badge,
                      maxLines: 1,
                      style: AppTypography.label(color: _warmGoldBright)
                          .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: AppTypography.title(color: Colors.white).copyWith(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: AppTypography.bodySecondary(
              color: Colors.white.withValues(alpha: 0.86),
            ).copyWith(fontSize: 13.5, height: 1.65),
          ),
        ],
      ),
    );
  }

  Widget _buildTermsTab({required bool isAr, required bool isDark}) {
    return ListView(
      key: const ValueKey('legal_terms_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _buildHeaderBanner(
          isAr: isAr,
          isDark: isDark,
          icon: Icons.description_outlined,
          badge: isAr
              ? 'الرياض · المملكة العربية السعودية · mashwar.sa'
              : 'Riyadh · Kingdom of Saudi Arabia · mashwar.sa',
          title: isAr
              ? 'شروط استخدام منصة رفيقك (RAFEEQAK)'
              : 'RAFEEQAK Terms of Use',
          subtitle: isAr
              ? 'تحكم هذه الشروط استخدامك لخدمات رفيقك في المملكة العربية السعودية، بما يشمل الرحلات المشتركة، إرسال الطرود على المسار، وطلبات التوريد والمهام الذكية.'
              : 'These terms govern your use of RAFEEQAK services in the Kingdom of Saudi Arabia, covering Shared Trips, On-Route Parcels, and Smart Supply & Errands.',
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.handyman_outlined,
          title: isAr
              ? 'نطاق الخدمة والأهلية داخل المملكة'
              : 'Platform Scope & Eligibility in Saudi Arabia',
          subtitle: isAr
              ? 'ساري في الرياض وكافة مناطق المملكة العربية السعودية'
              : 'Effective in Riyadh and across the Kingdom of Saudi Arabia',
          points: isAr
              ? const [
                  'تعمل منصة رفيقك (mashwar.sa) كمنصة تقنية سعودية لتنسيق الرحلات المشتركة، وتوصيل الطرود الخفيفة على المسار، وطلبات توريد مستلزمات المواقع والمهام داخل المملكة العربية السعودية.',
                  'يشترط لتقديم عروض التنفيذ أو قبول الطلبات استكمال توثيق الهوية الوطنية أو الإقامة المكونة من 10 أرقام واعتماد الحساب من فريق الامتثال في رفيقك.',
                  'يُحظر تماماً طلب أو نقل أي مواد محظورة نظاماً أو خطرة، ويلتزم المزود بإرفاق صورة فاتورة الشراء عند التوريد متى تطلب الطلب ذلك.',
                  'يُوثق التسليم الفعلي حصرياً عبر رمز التسليم الأحادي (OTP) الخاص بصاحب الطلب لحماية حقوق الطرفين.',
                ]
              : const [
                  'RAFEEQAK (mashwar.sa) operates as a Saudi technology coordination platform uniting Shared Trips, On-Route Parcels, and Smart Supply & Errands across the Kingdom of Saudi Arabia.',
                  'Providers submitting offers or fulfilling orders must complete 10-digit National ID / Iqama verification and hold active RAFEEQAK compliance approval.',
                  'Requesting or transporting unlawful or hazardous materials is strictly prohibited; providers must attach purchase invoices where applicable.',
                  'Actual handover completion is verified via the requester\'s single-use Handover OTP code to protect both parties.',
                ],
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.payments_outlined,
          title: isAr
              ? 'التسعير بالريال السعودي والتسوية المباشرة'
              : 'SAR Pricing & Direct Settlement',
          subtitle: isAr
              ? 'بالريال السعودي (ر.س) — الدفع النقدي عند الاستلام أو التحويل البنكي الموثّق'
              : 'Quoted in Saudi Riyals (SAR) — Cash on Delivery or Verified Bank Transfer',
          points: isAr
              ? const [
                  'تُعرض جميع الميزانيات وأسعار المقاعد والطرود وعروض التوريد بالريال السعودي (ر.س / SAR) بشفافية كاملة قبل التأكيد.',
                  'تتم التسوية المباشرة بين الأطراف عبر الدفع النقدي عند الاستلام أو التحويل البنكي المباشر مع إرفاق صورة إيصال التحويل للتوثيق.',
                  'لا تحتفظ منصة رفيقك بأرصدة محافظ رقمية مسبقة الدفع ولا تحجز أموال المستخدمين أو تعالج مدفوعات بطاقات داخل التطبيق في المرحلة الحالية.',
                ]
              : const [
                  'All seat prices, parcel fees, and supply offers are quoted transparently in Saudi Riyals (SAR / ر.س) prior to confirmation.',
                  'Settlement happens directly between members via Cash on Delivery or direct Manual Bank Transfer with uploaded transfer proof.',
                  'RAFEEQAK does not hold stored-value wallet balances, process in-app card custody, or lock customer funds during the current phase.',
                ],
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.policy_outlined,
          title: isAr
              ? 'الإفصاح التنظيمي والعلامة التجارية (SAIP / TGA / SAMA)'
              : 'Regulatory Scope & Trademark Notice (SAIP / TGA / SAMA)',
          subtitle: isAr
              ? 'ضوابط الامتثال التنظيمي في المملكة العربية السعودية'
              : 'Regulatory compliance framework in the Kingdom of Saudi Arabia',
          points: isAr
              ? [
                  AppEnvironment.pilotScopeDisclaimerAr,
                  AppEnvironment.passengerTransportNoticeAr,
                  AppEnvironment.paymentsEscrowNoticeAr,
                  'تخضع إجراءات العلامة التجارية «رفيقك / RAFEEQAK» في المملكة العربية السعودية لضوابط الهيئة السعودية للملكية الفكرية (SAIP) ووزارة التجارة.',
                ]
              : [
                  AppEnvironment.pilotScopeDisclaimerEn,
                  AppEnvironment.passengerTransportNoticeEn,
                  AppEnvironment.paymentsEscrowNoticeEn,
                  'The RAFEEQAK / رفيقك mark in the Kingdom of Saudi Arabia is governed by the Saudi Authority for Intellectual Property (SAIP) & Ministry of Commerce framework.',
                ],
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.health_and_safety_outlined,
          title: isAr
              ? 'السلامة والطوارئ والدعم'
              : 'Safety, Emergencies & Support',
          subtitle: isAr
              ? 'المركز الوطني للعمليات الأمنية (911) ودعم mashwar.sa'
              : 'Saudi National Emergency (911) & mashwar.sa Support',
          points: isAr
              ? const [
                  'في حالات الطوارئ الفورية على الطريق أو أثناء تنفيذ أي طلب داخل المملكة العربية السعودية، يرجى الاتصال فوراً برقم الطوارئ الموحّد 911.',
                  'للاستفسارات أو البلاغات التنظيمية، تواصل مع فريق رفيقك عبر البريد الإلكتروني support@mashwar.sa أو عبر موقعنا الرسمي mashwar.sa.',
                ]
              : const [
                  'For any urgent safety emergency on the road or during an order in Saudi Arabia, immediately call the unified emergency number 911.',
                  'For support or compliance inquiries, reach RAFEEQAK Operations at support@mashwar.sa or visit mashwar.sa.',
                ],
        ),
      ],
    );
  }

  Widget _buildPrivacyTab({required bool isAr, required bool isDark}) {
    return ListView(
      key: const ValueKey('legal_privacy_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _buildHeaderBanner(
          isAr: isAr,
          isDark: isDark,
          icon: Icons.shield_outlined,
          badge: isAr
              ? 'متوافق مع نظام PDPL · سدايا · الرياض'
              : 'Saudi PDPL Compliant · SDAIA · Riyadh',
          title: isAr
              ? 'سياسة الخصوصية وحماية البيانات الشخصية'
              : 'Privacy Policy & Personal Data Protection',
          subtitle: isAr
              ? 'نلتزم بحماية بياناتك وفق نظام حماية البيانات الشخصية السعودي (PDPL) الصادر عن الهيئة السعودية للبيانات والذكاء الاصطناعي (سدايا).'
              : 'We protect your data in accordance with the Saudi Personal Data Protection Law (PDPL) overseen by the Saudi Data & AI Authority (SDAIA).',
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.privacy_tip_outlined,
          title: isAr
              ? 'البيانات التي نجمعها وحقوق صاحب البيانات (PDPL)'
              : 'Data We Collect & Your Rights (Saudi PDPL)',
          subtitle: isAr
              ? 'ضوابط الخصوصية وحقوق أصحاب البيانات في المملكة العربية السعودية'
              : 'Data protection safeguards & data subject rights in Saudi Arabia',
          points: isAr
              ? const [
                  'تُجمع البيانات الأساسية (الاسم، البريد الإلكتروني، رقم الجوال السعودي +966) ووثائق الهوية الوطنية أو الإقامة (10 أرقام) بموافقة صريحة ولأغراض التحقق من الهوية وتنفيذ الطلبات فقط.',
                  'تُحفظ وثائق التحقق بصلاحيات وصول مقيدة للمستخدم نفسه وفريق الامتثال المخوّل فقط، وتُحمى رموز التسليم بتشفير أحادي الاتجاه غير قابل للاسترجاع.',
                  'تُشارك تفاصيل الموقع والتواصل بين صاحب الطلب والمزود المعتمد المكلف بالطلب النشط فقط، وتُستضاف البيانات عبر بنية سحابية مؤمّنة ومشفّرة أثناء النقل والتخزين.',
                  'حق الوصول والتصحيح والحذف: يحق للمستخدم تحديث بياناته أو حذف حسابه وملفات التوثيق نهائياً من داخل التطبيق فور عدم وجود طلبات نشطة أو نزاعات قائمة.',
                ]
              : const [
                  'Account details (name, email, +966 phone) and 10-digit National ID / Iqama identity documents are collected with explicit consent strictly for identity verification and order fulfillment.',
                  'Identity verification documents are isolated under strict owner and authorized compliance access only, and handover codes are protected with secure one-way encryption.',
                  'Contact and location details are shared strictly between the requester and the assigned approved provider on encrypted cloud infrastructure.',
                  'Right to Access, Correct & Delete: Users may update their profile or permanently delete their account and identity records in-app once active or disputed orders are closed.',
                ],
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.map_outlined,
          title: isAr
              ? 'خدمات الخرائط والملاحة الجغرافية (Google Maps Platform)'
              : 'Geolocation & Google Maps Platform',
          subtitle: isAr
              ? 'البحث المكاني وحساب المسارات وروابط الملاحة الخارجية'
              : 'Places Autocomplete, Route Estimation & External Navigation',
          points: isAr
              ? const [
                  'يدمج التطبيق ميزات البحث الجغرافي وحساب المسارات بين مدن المملكة (الرياض، جدة، الدمام، مكة وغيرها) من Google Maps Platform وفق شروط خدمة Google Maps (maps.google.com/help/terms_maps) وسياسة خصوصية Google (policies.google.com/privacy).',
                  'لا يتم تتبع الموقع الجغرافي في الخلفية دون إذن صريح وقابل للإلغاء من المستخدم، ولا تُستخدم بيانات الخرائط لتدريب أي نماذج ذكاء اصطناعي.',
                ]
              : const [
                  'This application integrates Google Maps Platform features across Saudi corridors (Riyadh, Jeddah, Dammam, Makkah, and more) governed by Google Maps Additional Terms (maps.google.com/help/terms_maps) and Google Privacy Policy (policies.google.com/privacy).',
                  'Location lookup requires explicit, revocable user consent, and map content is never cached beyond permitted session scope or used for model training.',
                ],
        ),
        const SizedBox(height: 16),
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.support_agent_rounded,
          title: isAr
              ? 'مسؤول حماية البيانات والتواصل'
              : 'Data Protection Officer & Contact',
          subtitle: isAr
              ? 'الرياض، المملكة العربية السعودية — privacy@mashwar.sa'
              : 'Riyadh, Kingdom of Saudi Arabia — privacy@mashwar.sa',
          points: isAr
              ? const [
                  'لأي استفسار متعلق ببياناتك الشخصية أو ممارسة حقوقك النظامية وفق نظام PDPL، تواصل معنا عبر البريد الإلكتروني privacy@mashwar.sa أو عبر البوابة mashwar.sa.',
                  'في الحالات الطارئة التي تتطلب تدخلاً أمنياً أو إسعافياً فورياً في المملكة، اتصل مباشرة بالرقم 911.',
                ]
              : const [
                  'For any inquiry regarding your personal data or exercising your rights under the Saudi PDPL, contact privacy@mashwar.sa or visit mashwar.sa.',
                  'For urgent security or medical emergencies in Saudi Arabia, dial 911 immediately.',
                ],
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<String> points,
  }) {
    final cardColor = isDark ? _darkCard : Colors.white;
    final cardBorder =
        isDark ? Colors.white.withValues(alpha: 0.10) : _softBorder;
    final titleColor = isDark ? Colors.white : _deepNavy;
    final subtitleColor = isDark
        ? Colors.white.withValues(alpha: 0.68)
        : const Color(0xFF64748B);
    final bodyColor = isDark
        ? Colors.white.withValues(alpha: 0.88)
        : const Color(0xFF1E293B);
    final iconBg = isDark
        ? _warmGold.withValues(alpha: 0.15)
        : const Color(0xFFF4F7FB);
    final iconColor = isDark ? _warmGoldBright : _deepNavy;

    return MashwarFadeSlideIn(
      offsetY: 10,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cardBorder, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: _deepNavy.withValues(alpha: isDark ? 0.28 : 0.05),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? _warmGold.withValues(alpha: 0.30)
                          : _softBorder,
                    ),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.title(color: titleColor).copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: AppTypography.label(color: subtitleColor)
                            .copyWith(fontSize: 12.5, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(
              height: 26,
              color: cardBorder,
            ),
            ...points.map(
              (point) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _warmGold,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        point,
                        style: AppTypography.bodySecondary(
                          color: bodyColor,
                        ).copyWith(
                          fontSize: 14,
                          height: 1.65,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. Backend API Readiness, Google Maps Platform Config & Data Contracts Inspector Screen
class BackendReadinessScreen extends StatefulWidget {
  const BackendReadinessScreen({super.key});

  @override
  State<BackendReadinessScreen> createState() => _BackendReadinessScreenState();
}

class _BackendReadinessScreenState extends State<BackendReadinessScreen> {
  final TextEditingController _baseUrlController = TextEditingController(
    text: ApiEndpoints.baseUrl,
  );
  final TextEditingController _mapsApiKeyController = TextEditingController();

  String _selectedModelPreview = 'UserModel';
  bool _isTestingEndpoint = false;
  bool _obscureMapsKey = true;
  bool _isTestingMapsRoute = false;
  int _selectedCorridorIndex = 0;
  RouteDetails? _testedRouteDetails;

  static const List<({String from, String to, String labelAr, String labelEn})>
      _corridorPresets = [
    (
      from: 'الرياض',
      to: 'الدمام',
      labelAr: 'الرياض ← الدمام',
      labelEn: 'Riyadh → Dammam',
    ),
    (
      from: 'جدة',
      to: 'مكة المكرمة',
      labelAr: 'جدة ← مكة المكرمة',
      labelEn: 'Jeddah → Makkah',
    ),
    (
      from: 'الدمام',
      to: 'الجبيل',
      labelAr: 'الدمام ← الجبيل',
      labelEn: 'Dammam → Jubail',
    ),
    (
      from: 'المنطقة الصناعية',
      to: 'ينبع',
      labelAr: 'الصناعية ← ينبع',
      labelEn: 'Industrial → Yanbu',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final preset = _corridorPresets[_selectedCorridorIndex];
    _testedRouteDetails = GoogleMapsService.estimateRouteSync(
      preset.from,
      preset.to,
    );
    GoogleMapsService.loadRuntimeApiKey().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _mapsApiKeyController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _getSampleJson(BuildContext context) {
    final auth = context.read<AuthProvider>();
    switch (_selectedModelPreview) {
      case 'UserModel':
        return auth.user.toJson();
      case 'RideModel':
        return MockData.initialRides.first.toJson();
      case 'ParcelModel':
        return MockData.activeParcel.toJson();
      case 'BoardAdModel':
        return MockData.initialBoardAds.first.toJson();
      default:
        return auth.user.toJson();
    }
  }

  Future<void> _simulateEndpointCall(String method, String path) async {
    setState(() => _isTestingEndpoint = true);
    final client = MashwarApiClient.instance;
    client.recordRequest(
      method,
      path,
      body: method == 'POST' ? _getSampleJson(context) : null,
      statusCode: method == 'POST' ? 201 : 200,
    );
    if (!mounted) return;
    setState(() => _isTestingEndpoint = false);
    final isAr = context.read<SettingsProvider?>()?.isArabic ?? true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم تسجيل طلب $method $path بنجاح في سجل API'
              : 'Recorded $method $path in live API log',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  Future<void> _saveRuntimeMapsKey(bool isAr) async {
    final candidate = _mapsApiKeyController.text.trim();
    if (candidate.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'أدخل مفتاح GOOGLE_MAPS_API_KEY أولاً للحفظ.'
                : 'Enter a GOOGLE_MAPS_API_KEY value first.',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    await GoogleMapsService.setRuntimeApiKey(candidate);
    _mapsApiKeyController.clear();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم حفظ مفتاح Google Maps محلياً وتفعيل Places API (New) و Routes API.'
              : 'Runtime Google Maps API key saved locally and activated.',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
    await _runLiveRouteTest();
  }

  Future<void> _clearRuntimeMapsKey(bool isAr) async {
    await GoogleMapsService.clearRuntimeApiKey();
    _mapsApiKeyController.clear();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم مسح مفتاح Google Maps المحلي والعودة لمحرك الخرائط المدمج.'
              : 'Cleared runtime Google Maps key; using built-in Geo Engine.',
        ),
        backgroundColor: AppColors.navy,
      ),
    );
  }

  Future<void> _runLiveRouteTest() async {
    setState(() => _isTestingMapsRoute = true);
    final preset = _corridorPresets[_selectedCorridorIndex];
    try {
      final result = await AppRepositories.instance.maps.getRouteDetails(
        preset.from,
        preset.to,
      );
      if (!mounted) return;
      setState(() {
        _testedRouteDetails = result;
        _isTestingMapsRoute = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isTestingMapsRoute = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider?>()?.isArabic ?? true;
    final prettyJson =
        const JsonEncoder.withIndent('  ').convert(_getSampleJson(context));
    final logs = MashwarApiClient.instance.recentLogs;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.slateBg,
        appBar: AppBar(
          title: Text(
            isAr
                ? 'جاهزية الباك إند وواجهات API'
                : 'Backend API & JSON Contracts',
            style: AppTypography.title().copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.navy,
              size: 19,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                // 1. Architecture Readiness Banner
                Container(
                  padding: const EdgeInsets.all(AppDimens.space16),
                  decoration: BoxDecoration(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.cloud_done_outlined,
                            color: AppColors.teal,
                          ),
                          const SizedBox(width: AppDimens.space8),
                          Expanded(
                            child: Text(
                              isAr
                                  ? 'التطبيق جاهز للربط المباشر مع الباك إند (Firebase / REST / Google Maps)'
                                  : 'Production-Ready Backend, Firebase & Google Maps Layer',
                              style: AppTypography.title(color: AppColors.teal)
                                  .copyWith(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const MashwarBadge(
                            customLabel: 'Ready v1',
                            type: BadgeType.verified,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.space8),
                      Text(
                        isAr
                            ? 'جميع الـ Models مزودة بـ fromJson / toJson / copyWith، مع طبقة MashwarApiClient و GoogleMapsService الموحدة.'
                            : 'All models expose strict JSON contracts alongside MashwarApiClient, Firebase repositories, and GoogleMapsService.',
                        style: AppTypography.bodySecondary(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // 2. Base URL Config
                MashwarSectionCard(
                  borderRadius: 16,
                  borderColor: AppColors.slateBorder,
                  padding: const EdgeInsets.all(AppDimens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'عنوان الخادم الأساسي (API Base URL)'
                            : 'Primary REST API Base URL',
                        style: AppTypography.title().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppDimens.space8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _baseUrlController,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.slateBg,
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(AppDimens.radiusField),
                              borderSide:
                                  const BorderSide(color: AppColors.slateBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(AppDimens.radiusField),
                              borderSide:
                                  const BorderSide(color: AppColors.slateBorder),
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.copy, size: 18),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: _baseUrlController.text),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isAr
                                          ? 'تم نسخ رابط الـ API الأساسي'
                                          : 'API Base URL copied',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // 3. JSON Model Contract Inspector (kept above-the-fold for instant inspection)
                MashwarSectionCard(
                  borderRadius: 16,
                  borderColor: AppColors.slateBorder,
                  padding: const EdgeInsets.all(AppDimens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isAr
                                  ? 'معاينة عقود البيانات (JSON Schema)'
                                  : 'Data Contract Inspector (JSON Schema)',
                              style: AppTypography.title().copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.copy_all_outlined,
                              color: AppColors.teal,
                            ),
                            tooltip: isAr ? 'نسخ JSON' : 'Copy JSON',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: prettyJson));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم نسخ JSON الخاص بـ $_selectedModelPreview'
                                        : 'Copied $_selectedModelPreview JSON',
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.space8),
                      Wrap(
                        spacing: AppDimens.space8,
                        runSpacing: 6,
                        children: [
                          'UserModel',
                          'RideModel',
                          'ParcelModel',
                          'BoardAdModel',
                        ].map((model) {
                          final selected = _selectedModelPreview == model;
                          return ChoiceChip(
                            label: Text(model),
                            selected: selected,
                            selectedColor: AppColors.tealSurface,
                            labelStyle: TextStyle(
                              color: selected
                                  ? AppColors.teal
                                  : AppColors.textSecondary,
                              fontWeight:
                                  selected ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedModelPreview = model),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppDimens.space12),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppDimens.space12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SelectableText(
                            prettyJson,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              color: Color(0xFF38BDF8),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // 4. Interactive Google Maps Platform Configuration & Live Route Test Card
                _buildGoogleMapsConfigCard(context, isAr),
                const SizedBox(height: AppDimens.space16),

                // 5. Endpoints List & Quick Test
                MashwarSectionCard(
                  borderRadius: 16,
                  borderColor: AppColors.slateBorder,
                  padding: const EdgeInsets.all(AppDimens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'نقاط الاتصال الجاهزة (REST Endpoints)'
                            : 'Ready REST Endpoints',
                        style: AppTypography.title().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppDimens.space12),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.sendPhoneOtp,
                        isAr ? 'إرسال رمز التحقق OTP' : 'Send Phone OTP',
                      ),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.verifyOtp,
                        isAr
                            ? 'تأكيد OTP وإصدار JWT'
                            : 'Verify OTP & Mint JWT',
                      ),
                      _buildEndpointRow(
                        'GET',
                        ApiEndpoints.userProfile,
                        isAr
                            ? 'جلب وتحديث ملف المستخدم'
                            : 'Fetch & Update User Profile',
                      ),
                      _buildEndpointRow(
                        'GET',
                        ApiEndpoints.searchRides,
                        isAr
                            ? 'البحث عن الرحلات المتاحة'
                            : 'Search Available Trips',
                      ),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.publishRide,
                        isAr
                            ? 'نشر رحلة سائق جديدة'
                            : 'Publish Traveler Trip',
                      ),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.bookings,
                        isAr
                            ? 'إنشاء حجز مقعد وتأكيد الدفع'
                            : 'Create Seat Booking',
                      ),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.parcels,
                        isAr
                            ? 'إنشاء طلب إرسال طرد مع كود استلام'
                            : 'Create Parcel Request with OTP',
                      ),
                      _buildEndpointRow(
                        'GET',
                        ApiEndpoints.boardAds,
                        isAr
                            ? 'جلب ونشر إعلانات لوحة المشاوير'
                            : 'List & Publish Route Ads',
                      ),
                      _buildEndpointRow(
                        'POST',
                        ApiEndpoints.walletDeposit,
                        isAr
                            ? 'شحن وسحب رصيد المحفظة'
                            : 'Wallet Ledger Operations',
                      ),
                      _buildEndpointRow(
                        'GET',
                        ApiEndpoints.adminKpiStats,
                        isAr
                            ? 'إحصائيات وتقارير لوحة الإدارة'
                            : 'Admin KPI & Operations Metrics',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // 6. Live API Request Log
                MashwarSectionCard(
                  borderRadius: 16,
                  borderColor: AppColors.slateBorder,
                  padding: const EdgeInsets.all(AppDimens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'سجل طلبات الشبكة الحية (${logs.length})'
                            : 'Live Network Request Log (${logs.length})',
                        style: AppTypography.title().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppDimens.space8),
                      MashwarButton(
                        text: isAr
                            ? 'اختبار طلب حي (GET /rides/search)'
                            : 'Simulate Request (GET /rides/search)',
                        variant: MashwarButtonVariant.secondary,
                        isLoading: _isTestingEndpoint,
                        onPressed: () => _simulateEndpointCall(
                          'GET',
                          ApiEndpoints.searchRides,
                        ),
                      ),
                      const SizedBox(height: AppDimens.space12),
                      if (logs.isEmpty)
                        Text(
                          isAr
                              ? 'اضغط "اختبار طلب حي" أو أي نقطة اتصال بالأعلى لمعاينة سجل الطلبات.'
                              : 'Tap "Simulate Request" or any endpoint above to inspect live logs.',
                          style: AppTypography.bodySecondary(),
                        )
                      else
                        ...logs.take(5).map(
                              (log) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimens.space8,
                                ),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Container(
                                    padding:
                                        const EdgeInsets.all(AppDimens.space8),
                                    decoration: BoxDecoration(
                                      color: AppColors.slateBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.slateBorder,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.teal,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            log.method,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            log.path,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${log.statusCode}',
                                          style: const TextStyle(
                                            color: AppColors.success,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // 7. System State Screens Inspector
                MashwarSectionCard(
                  borderRadius: 16,
                  borderColor: AppColors.slateBorder,
                  padding: const EdgeInsets.all(AppDimens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'معاينة شاشات وحالات النظام (System States)'
                            : 'System State Screens Preview',
                        style: AppTypography.title().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAr
                            ? 'تتيح هذه اللوحة فحص استجابة الواجهة لكل الحالات الاستثنائية كالتحديث والصيانة وانقطاع الاتصال.'
                            : 'Inspect how the application behaves under force updates, maintenance, offline mode, and expired sessions.',
                        style: AppTypography.bodySecondary(),
                      ),
                      const SizedBox(height: AppDimens.space16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 16,
                              color: AppColors.navy,
                            ),
                            label:
                                Text(isAr ? 'تحديث إجباري' : 'Force Update'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ForceUpdateScreen(),
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.build_circle_outlined,
                              size: 16,
                              color: AppColors.navy,
                            ),
                            label: Text(isAr ? 'شاشة الصيانة' : 'Maintenance'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MaintenanceScreen(),
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.wifi_off_rounded,
                              size: 16,
                              color: AppColors.navy,
                            ),
                            label:
                                Text(isAr ? 'انقطاع الاتصال' : 'Offline Mode'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const OfflineScreen(),
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: AppColors.coral,
                            ),
                            label: Text(isAr ? 'خطأ عام' : 'General Error'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const GeneralErrorScreen(),
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.lock_clock_rounded,
                              size: 16,
                              color: AppColors.navy,
                            ),
                            label: Text(
                              isAr ? 'انتهاء الجلسة' : 'Session Expired',
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SessionExpiredScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleMapsConfigCard(BuildContext context, bool isAr) {
    final hasKey = GoogleMapsService.hasActiveApiKey;
    final hasRuntime = GoogleMapsService.hasRuntimeApiKey;
    final hasCompileTime = GoogleMapsService.hasCompileTimeApiKey;
    final maskedKey = GoogleMapsService.maskedActiveApiKey;
    final preset = _corridorPresets[_selectedCorridorIndex];
    final route = _testedRouteDetails ??
        GoogleMapsService.estimateRouteSync(preset.from, preset.to);

    final statusLabel = hasRuntime
        ? (isAr ? 'مفتاح تشغيلي مفعّل' : 'Runtime Key Active')
        : (hasCompileTime
            ? (isAr ? 'مفتاح بناء مفعّل' : 'Compile-Time Key Active')
            : (isAr ? 'المحرك الجغرافي المدمج' : 'Built-in Geo Engine'));

    return Container(
      key: const ValueKey('backend_gmaps_config_card'),
      padding: const EdgeInsets.all(AppDimens.space16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasKey
              ? AppColors.teal.withValues(alpha: 0.45)
              : AppColors.slateBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: hasKey ? AppColors.tealSurface : AppColors.sand,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.map_rounded,
                      color: hasKey ? AppColors.teal : AppColors.navy,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'إعدادات Google Maps Platform واختبار المسارات'
                              : 'Google Maps Platform Config & Live Route Tester',
                          style: AppTypography.title().copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Places API (New) v1 · Routes API v2 · Maps URLs',
                          style: AppTypography.label(
                            color: AppColors.textSecondary,
                          ).copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              MashwarBadge(
                type: hasKey ? BadgeType.verified : BadgeType.confirmed,
                customLabel: statusLabel,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasKey
                ? (isAr
                    ? 'المفتاح النشط ($maskedKey) جاهز لطلبات Places API (New) عبر POST و Routes API v2 مع تراجع آمن تلقائي.'
                    : 'Active key ($maskedKey) is wired to Places API (New) POST & Routes API v2 with automatic resilient fallback.')
                : (isAr
                    ? 'يعمل التطبيق حالياً بمحرك السعودية والخليج المدمج (Haversine + المحاور السريعة) وروابط الملاحة الرسمية. يمكنك لصق مفتاح GOOGLE_MAPS_API_KEY أدناه للتفعيل الفوري وقت التشغيل دون إعادة بناء.'
                    : 'Currently running on the built-in Saudi Arabia & GCC Geo Engine + official Maps URLs. Paste a GOOGLE_MAPS_API_KEY below to enable live Places API (New) & Routes API at runtime.'),
            style: AppTypography.bodySmall(color: AppColors.textSecondary)
                .copyWith(height: 1.45),
          ),
          const SizedBox(height: 12),

          // Runtime API Key Input (Never hardcodes secrets; obscured by default)
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              key: const ValueKey('backend_gmaps_api_key_input'),
              controller: _mapsApiKeyController,
              obscureText: _obscureMapsKey,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.slateBg,
                hintText: 'AIza... (GOOGLE_MAPS_API_KEY)',
                prefixIcon: const Icon(
                  Icons.vpn_key_outlined,
                  size: 18,
                  color: AppColors.navy,
                ),
                suffixIcon: IconButton(
                  tooltip: _obscureMapsKey ? 'Show' : 'Hide',
                  icon: Icon(
                    _obscureMapsKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  onPressed: () =>
                      setState(() => _obscureMapsKey = !_obscureMapsKey),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.slateBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.slateBorder),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('backend_gmaps_save_key_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _saveRuntimeMapsKey(isAr),
                icon: const Icon(Icons.save_outlined, size: 16),
                label: Text(
                  isAr ? 'حفظ وتفعيل المفتاح' : 'Save Runtime Key',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              if (hasRuntime)
                OutlinedButton.icon(
                  key: const ValueKey('backend_gmaps_clear_key_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.slateBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _clearRuntimeMapsKey(isAr),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(
                    isAr ? 'مسح المفتاح المحلي' : 'Clear Saved Key',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'تنبيه أمان وتكلفة: قيّد مفتاح الإنتاج بنطاق HTTP Referrer أو حزمة qa.mashwar.app وواجهات Places API (New) و Routes API. قد يترتب على الاستخدام الفعلي رسوم فوترة على حساب Google Cloud.'
                : 'Security & Billing Notice: Restrict production keys by HTTP referrer / qa.mashwar.app bundle ID and limit to Places API (New) & Routes API. Google Maps Platform usage may incur Google Cloud billing costs.',
            style: AppTypography.label(color: AppColors.textSecondary)
                .copyWith(fontSize: 10.5, height: 1.4),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.slateBorder),
          ),

          // Live Corridor Tester
          Text(
            isAr
                ? 'اختبار حساب المسار والمحور السريع المباشر'
                : 'Live Corridor & Highway Route Tester',
            style: AppTypography.body(color: AppColors.navy)
                .copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(_corridorPresets.length, (idx) {
              final item = _corridorPresets[idx];
              final selected = _selectedCorridorIndex == idx;
              return ChoiceChip(
                key: ValueKey('backend_gmaps_preset_$idx'),
                label: Text(isAr ? item.labelAr : item.labelEn),
                selected: selected,
                selectedColor: AppColors.tealSurface,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  color: selected ? AppColors.tealDark : AppColors.navy,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) {
                  setState(() {
                    _selectedCorridorIndex = idx;
                    _testedRouteDetails = GoogleMapsService.estimateRouteSync(
                      item.from,
                      item.to,
                    );
                  });
                  _runLiveRouteTest();
                },
              );
            }),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.slateBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      isAr
                          ? 'المسافة: ${route.distanceKm.round()} كم'
                          : 'Distance: ${route.distanceKm.round()} km',
                      style: AppTypography.body(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    Text(
                      isAr
                          ? 'الزمن التقديري: ${route.durationMinutes} دقيقة'
                          : 'Est. Time: ${route.durationMinutes} min',
                      style: AppTypography.body(color: AppColors.teal)
                          .copyWith(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  route.corridorHighway(isArabic: isAr),
                  style: AppTypography.label(color: AppColors.navy)
                      .copyWith(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                if (route.originLat != null && route.destLat != null) ...[
                  const SizedBox(height: 3),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '(${route.originLat!.toStringAsFixed(4)}, ${route.originLng!.toStringAsFixed(4)}) → (${route.destLat!.toStringAsFixed(4)}, ${route.destLng!.toStringAsFixed(4)})',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  height: 230,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: MashwarEmbeddedGoogleMap(
                    origin: preset.from,
                    destination: preset.to,
                    vehicleMode: MashwarMapVehicleMode.trip,
                    showTraffic: true,
                    distanceKm: route.distanceKm,
                    durationMinutes: route.durationMinutes,
                    highwayName: route.corridorHighway(isArabic: isAr),
                    height: 230,
                    borderRadius: 11,
                    interactive: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('backend_gmaps_test_route_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _isTestingMapsRoute ? null : _runLiveRouteTest,
                      icon: _isTestingMapsRoute
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.teal,
                              ),
                            )
                          : const Icon(
                              Icons.refresh_rounded,
                              size: 15,
                              color: AppColors.teal,
                            ),
                      label: Text(
                        isAr ? 'اختبار حساب المسار الحي' : 'Test Live Route',
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('backend_gmaps_open_route_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => openMashwarInAppMap(
                        context,
                        origin: preset.from,
                        destination: preset.to,
                        vehicleMode: MashwarMapVehicleMode.trip,
                        showTraffic: true,
                        titleAr: preset.labelAr,
                        titleEn: preset.labelEn,
                      ),
                      icon: const Icon(
                        Icons.open_in_full_rounded,
                        size: 15,
                        color: AppColors.teal,
                      ),
                      label: Text(
                        isAr
                            ? 'تكبير الخريطة داخل التطبيق'
                            : 'Full-Screen In-App Map',
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEndpointRow(String method, String path, String description) {
    final isPost = method == 'POST';
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _simulateEndpointCall(method, path),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimens.space8),
        child: Row(
          children: [
            Container(
              width: 52,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: isPost ? AppColors.infoBg : AppColors.tealSurface,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                method,
                style: AppTypography.label(
                  color: isPost ? AppColors.info : AppColors.teal,
                ).copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: AppDimens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      path,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    description,
                    style: AppTypography.label(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.play_circle_outline,
              size: 20,
              color: AppColors.teal,
            ),
          ],
        ),
      ),
    );
  }
}
