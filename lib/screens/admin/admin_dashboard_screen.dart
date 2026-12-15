import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_embedded_google_map.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../data/models/admin_platform_models.dart';
import '../../data/models/worksite_models.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onJumpToModule;

  const AdminDashboardScreen({super.key, this.onJumpToModule});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _useLiveMap = true;
  bool _showTraffic = true;
  MashwarMapVehicleMode _previewMode = MashwarMapVehicleMode.opsLive;
  String? _selectedCorridorId;
  int _mapRefreshNonce = 0;
  final MashwarLiveMapController _dashboardMapController =
      MashwarLiveMapController();

  ({
    List<Map<String, Object?>> markers,
    int ridesCount,
    int parcelsCount,
    int worksitesCount,
    int disputesCount,
  }) _buildLiveOperationalMarkers(AdminProvider admin, bool isAr) {
    final markers = <Map<String, Object?>>[];
    final citySlotCounts = <String, int>{};

    MashwarGeoHubEntry? resolveHubFromCandidates(List<String?> candidates) {
      for (final raw in candidates) {
        final text = raw?.trim() ?? '';
        if (text.isEmpty) continue;
        final direct = GoogleMapsService.resolveHubEntry(text);
        if (direct != null) return direct;
        final parts = text.split(RegExp(r'[←→↔\->/،,|]+'));
        for (final part in parts) {
          final clean = part.trim();
          if (clean.isEmpty) continue;
          final partHub = GoogleMapsService.resolveHubEntry(clean);
          if (partHub != null) return partHub;
        }
        final lower = text.toLowerCase();
        for (final hub in GoogleMapsService.bilingualGeoCatalog) {
          if (text.contains(hub.nameAr) ||
              lower.contains(hub.nameEn.toLowerCase()) ||
              text.contains(hub.govAr)) {
            return hub;
          }
          for (final alias in hub.aliases) {
            if (alias.length >= 3 && lower.contains(alias.toLowerCase())) {
              return hub;
            }
          }
        }
      }
      return null;
    }

    ({double lat, double lng}) resolveJitteredCoords(List<String?> candidates) {
      final hub = resolveHubFromCandidates(candidates);
      var lat = hub?.lat ?? 24.7136;
      var lng = hub?.lng ?? 46.6753;
      if (!lat.isFinite || !lng.isFinite || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
        lat = 24.7136;
        lng = 46.6753;
      }
      final bucket = '${lat.toStringAsFixed(3)}_${lng.toStringAsFixed(3)}';
      final slot = citySlotCounts[bucket] ?? 0;
      citySlotCounts[bucket] = slot + 1;
      if (slot > 0) {
        final angle = slot * 2.399963229728653;
        final radius = 0.042 + ((slot - 1) ~/ 6) * 0.030;
        lat = (lat + math.cos(angle) * radius).clamp(16.2, 32.5);
        lng = (lng + math.sin(angle) * radius).clamp(34.5, 55.5);
      }
      return (lat: lat, lng: lng);
    }

    var ridesCount = 0;
    for (final r in admin.rides) {
      if (r.status == 'ملغاة') continue;
      final pt = resolveJitteredCoords([r.route, r.governorate]);
      ridesCount++;
      markers.add(<String, Object?>{
        'id': 'ride_${r.id}',
        'type': 'ride',
        'lat': pt.lat,
        'lng': pt.lng,
        'title': r.route,
        'subtitle': isAr
            ? 'السائق: ${r.driver} · ${r.seats} · ${r.time} · ${r.status}'
            : 'Driver: ${r.driver} · ${r.seats} · ${r.time} · ${r.status}',
      });
    }

    var parcelsCount = 0;
    for (final p in admin.parcels) {
      final pt = resolveJitteredCoords([p.route, p.governorate]);
      parcelsCount++;
      markers.add(<String, Object?>{
        'id': 'parcel_${p.id}',
        'type': 'parcel',
        'lat': pt.lat,
        'lng': pt.lng,
        'title': '${p.item} · ${p.route}',
        'subtitle': isAr
            ? '${p.fee.toStringAsFixed(0)} ر.س · ${p.status} · السائق: ${p.driver}'
            : '${p.fee.toStringAsFixed(0)} SAR · ${p.status} · Driver: ${p.driver}',
      });
    }

    var worksitesCount = 0;
    for (final w in admin.worksiteRequests) {
      if (w.status == WorkRequestStatus.cancelled) continue;
      final pt = resolveJitteredCoords([
        w.dropoffWorksite,
        w.pickupLocation,
        w.municipality,
      ]);
      worksitesCount++;
      final priceStr = w.effectiveTotalMinor.format(isArabic: isAr);
      markers.add(<String, Object?>{
        'id': 'worksite_${w.id}',
        'type': 'worksite',
        'lat': pt.lat,
        'lng': pt.lng,
        'title': w.title,
        'subtitle': isAr
            ? '${w.dropoffWorksite} · $priceStr · ${w.requesterName} · ${w.status.value}'
            : '${w.dropoffWorksite} · $priceStr · ${w.requesterName} · ${w.status.value}',
      });
    }

    var disputesCount = 0;
    for (final d in admin.disputes) {
      if (d.status == 'محلول') continue;
      final pt = resolveJitteredCoords([d.parcelOrRideDetails]);
      disputesCount++;
      markers.add(<String, Object?>{
        'id': 'dispute_${d.id}',
        'type': 'dispute',
        'lat': pt.lat,
        'lng': pt.lng,
        'title': '${d.category} (${d.type})',
        'subtitle': isAr
            ? '${d.parcelOrRideDetails} · ${d.complainantName} ضد ${d.againstName} · ${d.status}'
            : '${d.parcelOrRideDetails} · ${d.complainantName} vs ${d.againstName} · ${d.status}',
      });
    }

    return (
      markers: markers,
      ridesCount: ridesCount,
      parcelsCount: parcelsCount,
      worksitesCount: worksitesCount,
      disputesCount: disputesCount,
    );
  }

  AdminCorridorNode? _resolvePreviewCorridor(List<AdminCorridorNode> corridors) {
    if (corridors.isEmpty) return null;
    if (_selectedCorridorId != null) {
      for (final c in corridors) {
        if (c.id == _selectedCorridorId) return c;
      }
    }
    for (final c in corridors) {
      if (c.status == 'active' || c.status == 'peak') return c;
    }
    return corridors.first;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final openDisputesCount = admin.disputes.where((d) => d.status == 'مفتوح').length;
    final pendingDriversCount = admin.driverRequests.where((r) => r.status == 'قيد المراجعة').length;
    final pendingWorksiteKyc = admin.pendingVerificationsCount;
    final pendingProofsCount = admin.pendingPaymentProofsCount;
    final newInquiriesCount = admin.newInquiriesCount;
    final worksiteTotal = admin.worksiteRequests.length;
    final totalUsersCount = admin.users.length;
    final activeParcelsCount = admin.parcels.where((p) => p.status != 'تم التسليم').length;
    final totalSettlementSar = admin.kpiActiveEscrowHoldQar + admin.kpiReleasedTodayQar;

    final previewCorridor = _resolvePreviewCorridor(admin.corridors);
    final previewOrigin = previewCorridor?.fromCityAr ?? 'الرياض';
    final previewDestination = previewCorridor?.toCityAr ?? 'جدة';
    final previewRoute = GoogleMapsService.estimateRouteSync(previewOrigin, previewDestination);
    final previewHighway = (isAr
            ? previewRoute.corridorHighwayAr
            : previewRoute.corridorHighwayEn) ??
        (isAr ? 'شبكة الطرق السريعة بالمملكة' : 'KSA Expressway Network');
    final opsSnapshot = _buildLiveOperationalMarkers(admin, isAr);
    final isOpsLive = _previewMode == MashwarMapVehicleMode.opsLive;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Executive KSA Live Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF091624), Color(0xFF0F2A43), AdminThemeTokens.saudiEmerald],
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.35),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MashwarLivePulseDot(color: AdminThemeTokens.saudiEmeraldBright, size: 9),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        isAr
                            ? 'رفيقك السعودية · قيادة العمليات · 3 خدمات رئيسية · $worksiteTotal طلب توريد · ${admin.corridors.length} محور بالمملكة'
                            : 'RAFEEQAK KSA · Operations Command · 3 Core Pillars · $worksiteTotal Supply Orders · ${admin.corridors.length} KSA Corridors',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _bannerTag(
                      isAr ? 'السعودية 🇸🇦' : 'KSA 🇸🇦',
                      AdminThemeTokens.saudiEmeraldBright,
                    ),
                    _bannerTag(
                      'v2.5.0',
                      const Color(0xFFFDE68A),
                    ),
                    _bannerTag(
                      isAr
                          ? 'الفترة: ${admin.periodLabelFor(true)}'
                          : 'Period: ${admin.periodLabelFor(false)}',
                      AppColors.gold,
                    ),
                    _bannerTag(
                      'ENV: ${admin.activeEnvironment.toUpperCase()}',
                      const Color(0xFF5EEAD4),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // v2.5.0 Live Platform Readiness & Capabilities Strip
          AdminSectionCard(
            key: const ValueKey('admin_v25_readiness_strip'),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AdminThemeTokens.saudiEmerald,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'KSA · v2.5.0',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isAr
                                ? 'جاهزية المنصة والقدرات التشغيلية الحية'
                                : 'Live Platform Readiness & Capabilities',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: t.isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.38),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const MashwarLivePulseDot(color: Color(0xFF10B981), size: 7),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isAr ? 'جميع الأنظمة مستقرة' : 'All Systems Operational',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, capConstraints) {
                    final cw = capConstraints.maxWidth;
                    final capCols = cw >= 1080 ? 4 : (cw >= 560 ? 2 : 1);
                    final tileWidth = (cw - (10 * (capCols - 1))) / capCols;
                    final totalPendingKyc = pendingDriversCount + pendingWorksiteKyc;

                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: tileWidth,
                          child: _capabilityTile(
                            key: const ValueKey('dash_cap_kyc'),
                            t: t,
                            icon: Icons.verified_user_rounded,
                            accentColor: totalPendingKyc > 0
                                ? const Color(0xFFD97706)
                                : t.accentTeal,
                            title: isAr
                                ? 'توثيق KYC صارم (بلا تفعيل تلقائي)'
                                : 'Strict Zero-Auto-Verify KYC',
                            subtitle: isAr
                                ? 'مراجعة يدوية للهوية الوطنية / الإقامة (10 أرقام) ورخص القيادة'
                                : 'Manual Saudi ID / Iqama (10-digit) & license review',
                            badgeText: isAr
                                ? '$totalPendingKyc معلّق'
                                : '$totalPendingKyc Pending',
                            onTap: () => widget.onJumpToModule?.call(1),
                          ),
                        ),
                        SizedBox(
                          width: tileWidth,
                          child: _capabilityTile(
                            key: const ValueKey('dash_cap_webrtc'),
                            t: t,
                            icon: Icons.spatial_audio_off_rounded,
                            accentColor: t.accentTeal,
                            title: isAr
                                ? 'مكالمات WebRTC والدردشة الحية'
                                : 'In-App WebRTC Voice & Chat',
                            subtitle: isAr
                                ? 'قنوات voice_calls + إيصالات القراءة نشطة'
                                : 'voice_calls signaling + read receipts active',
                            badgeText: isAr ? 'نشط' : 'Active',
                            onTap: () => widget.onJumpToModule?.call(3),
                          ),
                        ),
                        SizedBox(
                          width: tileWidth,
                          child: _capabilityTile(
                            key: const ValueKey('dash_cap_tracking'),
                            t: t,
                            icon: Icons.share_location_rounded,
                            accentColor: t.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
                            title: isAr
                                ? 'تتبع الضيوف /track/ والمزامنة الحية'
                                : 'Guest Tracking /track/ & Live Sync',
                            subtitle: isAr
                                ? 'platform_config/global + ${admin.corridors.length} محوراً في المملكة'
                                : 'platform_config/global + ${admin.corridors.length} KSA Corridors',
                            badgeText: isAr ? 'متزامن' : 'Live Sync',
                            onTap: () => widget.onJumpToModule?.call(9),
                          ),
                        ),
                        SizedBox(
                          width: tileWidth,
                          child: _capabilityTile(
                            key: const ValueKey('dash_cap_security'),
                            t: t,
                            icon: Icons.admin_panel_settings_rounded,
                            accentColor: t.isDark ? AppColors.gold : AdminThemeTokens.saudiEmerald,
                            title: isAr
                                ? 'الأمان وصلاحيات 5 أدوار RBAC'
                                : 'Security & 5-Role RBAC',
                            subtitle: isAr
                                ? 'قواعد Firestore/Storage + عزل parcel_secrets و work_request_secrets'
                                : 'Firestore/Storage rules + parcel_secrets / work_request_secrets',
                            badgeText: isAr ? '5 أدوار' : '5 Roles',
                            onTap: () => widget.onJumpToModule?.call(6),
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

          // Executive 6-Card Operational KPI Grid (Every KPI jumps to its module)
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1320 ? 6 : (w >= 900 ? 3 : (w >= 500 ? 2 : 1));
              final cardWidth = (w - (14 * (cols - 1))) / cols;

              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'إجمالي المستخدمين' : 'Total Users',
                      value: '$totalUsersCount',
                      deltaText: admin.kpiNewUsersSubtextFor(isAr),
                      accentColor: t.accentPrimary,
                      icon: Icons.people_alt_rounded,
                      onTap: () => widget.onJumpToModule?.call(2),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'الرحلات النشطة' : 'Active Rides',
                      value: '${admin.kpiPublishedRides}',
                      deltaText: admin.kpiPublishedRidesSubtextFor(isAr),
                      accentColor: t.accentSaudiEmerald,
                      icon: Icons.directions_car_filled_rounded,
                      onTap: () => widget.onJumpToModule?.call(3),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'الطرود الجارية' : 'Active Parcels',
                      value: '$activeParcelsCount',
                      deltaText: admin.kpiParcelSuccessRateFor(isAr),
                      accentColor: t.accentTeal,
                      icon: Icons.inventory_2_rounded,
                      onTap: () => widget.onJumpToModule?.call(3),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'طلبات التوريد' : 'Supply Orders',
                      value: '$worksiteTotal',
                      deltaText: isAr
                          ? '$pendingWorksiteKyc توثيق · $pendingProofsCount تحويل'
                          : '$pendingWorksiteKyc KYC · $pendingProofsCount proofs',
                      accentColor: AdminThemeTokens.warmGold,
                      icon: Icons.engineering_rounded,
                      onTap: () => widget.onJumpToModule?.call(13),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'التسويات المالية (ر.س)' : 'Settlements (SAR)',
                      value: totalSettlementSar.toStringAsFixed(0),
                      deltaText: isAr
                          ? '${admin.kpiNetPlatformCommissionQar.toStringAsFixed(1)} ر.س صافي'
                          : '${admin.kpiNetPlatformCommissionQar.toStringAsFixed(1)} SAR net',
                      accentColor: t.accentSaudiEmerald,
                      icon: Icons.account_balance_wallet_rounded,
                      onTap: () => widget.onJumpToModule?.call(10),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: AdminKpiCard(
                      title: isAr ? 'البلاغات المفتوحة' : 'Open Disputes',
                      value: '$openDisputesCount',
                      deltaText: isAr
                          ? '$newInquiriesCount استفسار موقع جديد'
                          : '$newInquiriesCount new inquiries',
                      accentColor: t.accentCoral,
                      icon: Icons.report_problem_rounded,
                      onTap: () => widget.onJumpToModule?.call(4),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Quick Command Actions Strip (1-Click Jump to Core Modules)
          AdminSectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AdminThemeTokens.warmGold,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isAr ? 'إجراءات القيادة السريعة:' : 'Quick Command Actions:',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _quickActionBtn(
                      icon: Icons.people_alt_rounded,
                      label: isAr ? 'التحكم بالمستخدمين' : 'Users Control',
                      color: t.accentPrimary,
                      onTap: () => widget.onJumpToModule?.call(2),
                    ),
                    _quickActionBtn(
                      icon: Icons.verified_user_rounded,
                      label: isAr
                          ? (pendingDriversCount > 0 ? 'توثيق السائقين ($pendingDriversCount)' : 'توثيق السائقين')
                          : (pendingDriversCount > 0 ? 'Driver KYC ($pendingDriversCount)' : 'Driver KYC'),
                      color: const Color(0xFFD97706),
                      onTap: () => widget.onJumpToModule?.call(1),
                    ),
                    _quickActionBtn(
                      icon: Icons.map_rounded,
                      label: isAr ? 'خرائط المسارات' : 'Corridor Maps',
                      color: t.accentSaudiEmerald,
                      onTap: () => widget.onJumpToModule?.call(9),
                    ),
                    _quickActionBtn(
                      icon: Icons.settings_suggest_rounded,
                      label: isAr ? 'إعدادات التطبيق' : 'App Settings',
                      color: t.accentTeal,
                      onTap: () => widget.onJumpToModule?.call(5),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // GMV Telemetry Chart + MASHWAR Live Corridor Map
          LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 960;
              final telemetryCard = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isAr ? 'حركة الطلبات والتسويات الأسبوعية (ر.س)' : 'Weekly Order Volume & Settlements (SAR)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${admin.kpiNetPlatformCommissionQar.toStringAsFixed(1)} ${isAr ? "ر.س صافي" : "SAR Net"}',
                          style: TextStyle(color: t.accentTeal, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AdminTelemetryLineChart(
                      primarySeries: admin.weeklyPrimaryVolumeSeries,
                      secondarySeries: admin.weeklySecondaryVolumeSeries,
                      labels: admin.weeklyChartLabels(isAr),
                      primaryColor: t.isDark ? AppColors.gold : AppColors.navy,
                      secondaryColor: AppColors.teal,
                    ),
                  ],
                ),
              );

              final mapCard = AdminSectionCard(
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
                            const MashwarLivePulseDot(
                              color: AdminThemeTokens.saudiEmeraldBright,
                              size: 8,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                isAr
                                    ? (isOpsLive
                                        ? 'خريطة العمليات الحية بالمملكة'
                                        : 'معاينة المسار السعودي الحي')
                                    : (isOpsLive
                                        ? 'KSA Live Operations Map'
                                        : 'Saudi Corridor Route Preview'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AdminFilterPill(
                              label: isAr ? 'خريطة حية' : 'Live Map',
                              icon: Icons.map_rounded,
                              selected: _useLiveMap,
                              onTap: () => setState(() => _useLiveMap = true),
                            ),
                            AdminFilterPill(
                              label: isAr ? 'مخطط تكتيكي' : 'Tactical Canvas',
                              icon: Icons.hub_rounded,
                              selected: !_useLiveMap,
                              onTap: () => setState(() => _useLiveMap = false),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: t.accentPrimary,
                              ),
                              onPressed: () => widget.onJumpToModule?.call(9),
                              child: Text(
                                isAr ? 'كل المحاور' : 'All Corridors',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    // Real Live Operational Summary Counters
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.border),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _opsSummaryChip(
                            t: t,
                            color: t.isDark ? const Color(0xFF38BDF8) : AppColors.navy,
                            icon: Icons.directions_car_rounded,
                            label: isAr
                                ? '${opsSnapshot.ridesCount} رحلة'
                                : '${opsSnapshot.ridesCount} Rides',
                          ),
                          _opsSummaryChip(
                            t: t,
                            color: AdminThemeTokens.warmGold,
                            icon: Icons.inventory_2_rounded,
                            label: isAr
                                ? '${opsSnapshot.parcelsCount} طرد'
                                : '${opsSnapshot.parcelsCount} Parcels',
                          ),
                          _opsSummaryChip(
                            t: t,
                            color: AdminThemeTokens.saudiEmerald,
                            icon: Icons.local_shipping_rounded,
                            label: isAr
                                ? '${opsSnapshot.worksitesCount} توريد'
                                : '${opsSnapshot.worksitesCount} Supply',
                          ),
                          _opsSummaryChip(
                            t: t,
                            color: AppColors.coral,
                            icon: Icons.warning_amber_rounded,
                            label: isAr
                                ? '${opsSnapshot.disputesCount} نزاع'
                                : '${opsSnapshot.disputesCount} Disputes',
                          ),
                        ],
                      ),
                    ),
                    // Interactive Saudi Corridor Selector Pills (Instant Switching)
                    if (admin.corridors.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: admin.corridors.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (ctx, idx) {
                            final c = admin.corridors[idx];
                            final isSel = !isOpsLive && previewCorridor?.id == c.id;
                            return AdminFilterPill(
                              label: c.routeLabel(isAr),
                              selected: isSel,
                              accentColor: AdminThemeTokens.saudiEmerald,
                              onTap: () {
                                setState(() {
                                  _selectedCorridorId = c.id;
                                  _previewMode = MashwarMapVehicleMode.trip;
                                });
                                admin.selectCorridor(c.id);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_useLiveMap) ...[
                          AdminFilterPill(
                            label: isAr ? 'العمليات الحية' : 'Live Ops',
                            icon: Icons.radar_rounded,
                            selected: _previewMode == MashwarMapVehicleMode.opsLive,
                            accentColor: AdminThemeTokens.saudiEmerald,
                            onTap: () => setState(() => _previewMode = MashwarMapVehicleMode.opsLive),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'معاينة مسار' : 'Inspect Route',
                            icon: Icons.alt_route_rounded,
                            selected: _previewMode == MashwarMapVehicleMode.trip,
                            onTap: () => setState(() => _previewMode = MashwarMapVehicleMode.trip),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'مسار توريد' : 'Supply Route',
                            icon: Icons.local_shipping_rounded,
                            selected: _previewMode == MashwarMapVehicleMode.supply,
                            onTap: () => setState(() => _previewMode = MashwarMapVehicleMode.supply),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'الزحمة الحية' : 'Traffic',
                            icon: Icons.traffic_rounded,
                            selected: _showTraffic,
                            accentColor: AdminThemeTokens.saudiEmerald,
                            onTap: () => setState(() => _showTraffic = !_showTraffic),
                          ),
                        ],
                        AdminFilterPill(
                          label: isAr ? 'تحديث الخريطة' : 'Refresh Map',
                          icon: Icons.refresh_rounded,
                          selected: false,
                          onTap: () {
                            setState(() => _mapRefreshNonce++);
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isOpsLive
                                      ? (isAr
                                          ? 'تم تحديث خريطة العمليات الحية (${opsSnapshot.markers.length} نقطة)'
                                          : 'Live ops map refreshed (${opsSnapshot.markers.length} markers)')
                                      : (isAr
                                          ? 'تم تحديث خريطة المسار ($previewOrigin ↔ $previewDestination)'
                                          : 'Map refreshed ($previewOrigin ↔ $previewDestination)'),
                                ),
                                backgroundColor: AdminThemeTokens.saudiEmerald,
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                        AdminFilterPill(
                          label: isAr ? 'تكبير' : 'Expand',
                          icon: Icons.open_in_full_rounded,
                          selected: false,
                          onTap: () => openMashwarInAppMap(
                            context,
                            titleAr: isOpsLive
                                ? 'خريطة العمليات الحية بالمملكة'
                                : (previewCorridor?.routeLabel(true) ?? 'الرياض ↔ جدة'),
                            titleEn: isOpsLive
                                ? 'KSA Live Operations Map'
                                : (previewCorridor?.routeLabel(false) ?? 'Riyadh ↔ Jeddah'),
                            origin: previewOrigin,
                            destination: previewDestination,
                            vehicleMode: _previewMode,
                            showTraffic: _showTraffic,
                            stylePreset: t.isDark
                                ? MashwarMapStylePreset.night
                                : MashwarMapStylePreset.standard,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 280,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _useLiveMap
                            ? MashwarEmbeddedGoogleMap(
                                key: ValueKey(
                                  isOpsLive
                                      ? 'admin_dash_ops_live_${_showTraffic}_$_mapRefreshNonce'
                                      : 'admin_dash_map_${previewCorridor?.id ?? 'riyadh_jeddah'}_${_previewMode.name}_${_showTraffic}_$_mapRefreshNonce',
                                ),
                                controller: _dashboardMapController,
                                operationalMarkers: opsSnapshot.markers,
                                origin: isOpsLive ? null : previewOrigin,
                                destination: isOpsLive ? null : previewDestination,
                                lat: isOpsLive ? 24.7136 : previewRoute.originLat,
                                lng: isOpsLive ? 46.6753 : previewRoute.originLng,
                                distanceKm: isOpsLive ? null : previewRoute.distanceKm,
                                durationMinutes: isOpsLive ? null : previewRoute.durationMinutes,
                                highwayName: isOpsLive ? null : previewHighway,
                                vehicleMode: _previewMode,
                                showTraffic: _showTraffic,
                                showNearbyCars: !isOpsLive,
                                stylePreset: t.isDark
                                    ? MashwarMapStylePreset.night
                                    : MashwarMapStylePreset.standard,
                                height: 280,
                                borderRadius: 14,
                              )
                            : _buildSaudiTacticalPreview(
                                t: t,
                                isAr: isAr,
                                origin: previewOrigin,
                                destination: previewDestination,
                                distanceKm: previewRoute.distanceKm,
                                durationMinutes: previewRoute.durationMinutes,
                                highway: previewHighway,
                                activeProviders: previewCorridor?.activeProviders ?? 0,
                              ),
                      ),
                    ),
                  ],
                ),
              );

              if (isStacked) {
                return Column(
                  children: [
                    telemetryCard,
                    const SizedBox(height: 16),
                    mapCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: telemetryCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: mapCard),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Service Mix Breakdown + Live Corridor Performance Table
          LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 960;
              final serviceMixCard = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'توزيع الطلبات حسب خطوط الخدمة' : 'Order Volume Across Service Lines',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 14),
                    for (final svc in admin.servicesCatalog) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    isAr ? svc.nameAr : svc.nameEn,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: t.textPrimary, fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${svc.activeOrdersCount} (${svc.commissionPct.toStringAsFixed(0)}%)',
                                  style: TextStyle(color: t.textSecondary, fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: svc.activeOrdersCount <= 0
                                    ? 0.0
                                    : (svc.activeOrdersCount / 100.0).clamp(0.08, 1.0),
                                minHeight: 7,
                                backgroundColor: t.surfaceMuted,
                                valueColor: AlwaysStoppedAnimation(Color(svc.accentHex)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );

              final corridorsCard = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'أداء محاور السفر والإمداد الرئيسية' : 'Key Corridor Performance',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    AdminAdaptiveDataView(
                      items: admin.corridors.take(4).toList(),
                      minTableWidth: 460,
                      columns: [
                        DataColumn(label: Text(isAr ? 'المحور' : 'Corridor')),
                        DataColumn(label: Text(isAr ? 'الطلبات' : 'Requests')),
                        DataColumn(label: Text(isAr ? 'التحويل' : 'Conv.')),
                        DataColumn(label: Text(isAr ? 'التحفيز' : 'Boost')),
                      ],
                      buildRow: (c) => DataRow(
                        cells: [
                          DataCell(Text(c.routeLabel(isAr), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                          DataCell(Text('${c.openRequests}')),
                          DataCell(Text('${c.conversionPct.toStringAsFixed(0)}%', style: TextStyle(color: t.accentTeal, fontWeight: FontWeight.bold))),
                          DataCell(Text('${c.incentiveMultiplier.toStringAsFixed(2)}x', style: const TextStyle(fontWeight: FontWeight.bold))),
                        ],
                      ),
                      buildMobileCard: (ctx, c) => Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                c.routeLabel(isAr),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('${c.conversionPct.toStringAsFixed(0)}% · ${c.incentiveMultiplier.toStringAsFixed(2)}x', style: TextStyle(color: t.accentTeal, fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );

              if (isStacked) {
                return Column(
                  children: [
                    serviceMixCard,
                    const SizedBox(height: 16),
                    corridorsCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: serviceMixCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: corridorsCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSaudiTacticalPreview({
    required AdminThemeTokens t,
    required bool isAr,
    required String origin,
    required String destination,
    required double distanceKm,
    required int durationMinutes,
    required String highway,
    required int activeProviders,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: t.isDark
              ? const [Color(0xFF071627), Color(0xFF0D253E)]
              : const [AdminThemeTokens.deepNavy, Color(0xFF133457)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.35),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const MashwarLivePulseDot(
                color: AdminThemeTokens.saudiEmeraldBright,
                size: 8,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr ? 'مخطط المسار السعودي التكتيكي · KSA' : 'Saudi Tactical Corridor Canvas · KSA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AdminThemeTokens.saudiEmeraldBright,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AdminThemeTokens.warmGold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AdminThemeTokens.warmGold.withValues(alpha: 0.45)),
                ),
                child: Text(
                  isAr ? '$activeProviders منفذ' : '$activeProviders active',
                  style: const TextStyle(
                    color: AdminThemeTokens.warmGold,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Flexible(
                child: _tacticalNode(origin, AdminThemeTokens.saudiEmeraldBright),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        highway,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: 3,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              AdminThemeTokens.saudiEmeraldBright,
                              AdminThemeTokens.warmGold,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Flexible(
                child: _tacticalNode(destination, AdminThemeTokens.warmGold),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _bannerTag(
                '${distanceKm.toStringAsFixed(0)} ${isAr ? "كم" : "km"}',
                Colors.white,
              ),
              _bannerTag(
                '$durationMinutes ${isAr ? "دقيقة" : "min"}',
                AdminThemeTokens.warmGold,
              ),
              _bannerTag(
                isAr ? 'المركز: الرياض (24.71, 46.68)' : 'Center: Riyadh (24.71, 46.68)',
                AdminThemeTokens.saudiEmeraldBright,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tacticalNode(String label, Color color) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on_rounded, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11),
      ),
    );
  }

  Widget _capabilityTile({
    Key? key,
    required AdminThemeTokens t,
    required IconData icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    required String badgeText,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: t.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: accentColor.withValues(alpha: t.isDark ? 0.12 : 0.06),
        splashColor: accentColor.withValues(alpha: 0.14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: t.isDark ? 0.20 : 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 16, color: accentColor),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: t.isDark ? 0.20 : 0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.35),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 10.5,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _opsSummaryChip({
    required AdminThemeTokens t,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: t.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.34)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.isDark ? Colors.white : color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: color.withValues(alpha: 0.18),
        splashColor: color.withValues(alpha: 0.22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
