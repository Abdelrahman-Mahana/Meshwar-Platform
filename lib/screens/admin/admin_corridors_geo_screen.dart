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

class AdminCorridorsGeoScreen extends StatefulWidget {
  const AdminCorridorsGeoScreen({super.key});

  @override
  State<AdminCorridorsGeoScreen> createState() =>
      _AdminCorridorsGeoScreenState();
}

class _AdminCorridorsGeoScreenState extends State<AdminCorridorsGeoScreen> {
  static const double _riyadhCenterLat = 24.7136;
  static const double _riyadhCenterLng = 46.6753;

  String _statusFilter = 'all';
  bool _useLiveMap = true;
  bool _showTraffic = true;
  MashwarMapVehicleMode _vehicleMode = MashwarMapVehicleMode.opsLive;
  int _mapRefreshNonce = 0;
  final MashwarLiveMapController _liveMapController = MashwarLiveMapController();

  ({
    List<Map<String, Object?>> markers,
    int mappedHubs,
    int mappedCorridors,
    int ridesCount,
    int parcelsCount,
    int worksitesCount,
    int disputesCount,
  }) _buildOperationalMarkers(AdminProvider admin, bool isAr) {
    final corridors = admin.corridors;
    final byHubId = <String, _HubMarkerAggregate>{};
    var mappedCorridors = 0;

    MashwarGeoHubEntry? resolveValidHub(String ar, String en) {
      final hub = GoogleMapsService.resolveHubEntry(ar) ??
          GoogleMapsService.resolveHubEntry(en);
      if (hub == null) return null;
      if (!hub.lat.isFinite ||
          !hub.lng.isFinite ||
          hub.lat < -90 ||
          hub.lat > 90 ||
          hub.lng < -180 ||
          hub.lng > 180) {
        return null;
      }
      return hub;
    }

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

    int statusRank(String status) {
      if (status == 'peak') return 3;
      if (status == 'active') return 2;
      if (status == 'paused') return 1;
      return 0;
    }

    for (final corridor in corridors) {
      final fromHub = resolveValidHub(corridor.fromCityAr, corridor.fromCityEn);
      final toHub = resolveValidHub(corridor.toCityAr, corridor.toCityEn);
      if (fromHub == null && toHub == null) continue;
      mappedCorridors++;

      for (final hub in [if (fromHub != null) fromHub, if (toHub != null) toHub]) {
        final existing = byHubId[hub.id];
        if (existing == null) {
          byHubId[hub.id] = _HubMarkerAggregate(
            hub: hub,
            corridorCount: 1,
            activeProviders: corridor.activeProviders,
            openRequests: corridor.openRequests,
            status: corridor.status,
          );
        } else {
          existing.corridorCount += 1;
          existing.activeProviders += corridor.activeProviders;
          existing.openRequests += corridor.openRequests;
          if (statusRank(corridor.status) > statusRank(existing.status)) {
            existing.status = corridor.status;
          }
        }
      }
    }

    final markers = <Map<String, Object?>>[];
    final citySlotCounts = <String, int>{};

    ({double lat, double lng}) resolveJitteredCoords(List<String?> candidates) {
      final hub = resolveHubFromCandidates(candidates);
      var lat = hub?.lat ?? _riyadhCenterLat;
      var lng = hub?.lng ?? _riyadhCenterLng;
      if (!lat.isFinite || !lng.isFinite || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
        lat = _riyadhCenterLat;
        lng = _riyadhCenterLng;
      }
      final bucket = '${lat.toStringAsFixed(3)}_${lng.toStringAsFixed(3)}';
      final slot = citySlotCounts[bucket] ?? 0;
      citySlotCounts[bucket] = slot + 1;
      if (slot > 0) {
        final angle = slot * 2.399963229728653;
        final radius = 0.045 + ((slot - 1) ~/ 6) * 0.032;
        lat = (lat + math.cos(angle) * radius).clamp(16.2, 32.5);
        lng = (lng + math.sin(angle) * radius).clamp(34.5, 55.5);
      }
      return (lat: lat, lng: lng);
    }

    // 1. Subtle Saudi Corridor Hub Pins
    for (final agg in byHubId.values) {
      final title = isAr ? agg.hub.nameAr : agg.hub.nameEn;
      final statusText = _statusLabel(agg.status, isAr);
      final subtitle = isAr
          ? '${agg.corridorCount} محور · ${agg.activeProviders} منفذ · $statusText'
          : '${agg.corridorCount} corridors · ${agg.activeProviders} providers · $statusText';
      final bucket =
          '${agg.hub.lat.toStringAsFixed(3)}_${agg.hub.lng.toStringAsFixed(3)}';
      citySlotCounts[bucket] = (citySlotCounts[bucket] ?? 0) + 1;
      markers.add(<String, Object?>{
        'id': 'hub_${agg.hub.id}',
        'lat': agg.hub.lat,
        'lng': agg.hub.lng,
        'title': title,
        'subtitle': subtitle,
        'type': 'hub',
      });
    }

    // 2. Real Live Rides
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

    // 3. Real Route Parcels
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

    // 4. Real Worksite Supply Requests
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

    // 5. Real Active Disputes / Alerts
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
      mappedHubs: byHubId.length,
      mappedCorridors: mappedCorridors,
      ridesCount: ridesCount,
      parcelsCount: parcelsCount,
      worksitesCount: worksitesCount,
      disputesCount: disputesCount,
    );
  }

  Future<void> _confirmDeleteCorridor(
    BuildContext context,
    AdminProvider admin,
    AdminCorridorNode corridor,
    bool isAr,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isAr ? 'حذف المسار السعودي' : 'Delete Saudi Corridor',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          isAr
              ? 'هل تريد حذف المحور "${corridor.routeLabel(true)}" من الخريطة التشغيلية؟'
              : 'Remove corridor "${corridor.routeLabel(false)}" from active operations?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isAr ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    admin.corridors.removeWhere((c) => c.id == corridor.id);
    final nextId = admin.corridors.isNotEmpty ? admin.corridors.first.id : '';
    admin.selectCorridor(nextId);
    if (mounted) setState(() {});

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم حذف المحور "${corridor.routeLabel(true)}" بنجاح'
              : 'Deleted corridor "${corridor.routeLabel(false)}"',
        ),
        backgroundColor: AppColors.coral,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _cycleCorridorStatus(
    BuildContext context,
    AdminProvider admin,
    AdminCorridorNode corridor,
    bool isAr,
  ) {
    final nextStatus = corridor.status == 'active'
        ? 'peak'
        : (corridor.status == 'peak' ? 'paused' : 'active');
    admin.setCorridorStatus(corridor.id, nextStatus);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم تحديث حالة "${corridor.routeLabel(true)}" إلى ${_statusLabel(nextStatus, true)}'
              : 'Updated "${corridor.routeLabel(false)}" to ${_statusLabel(nextStatus, false)}',
        ),
        backgroundColor: _statusColor(nextStatus),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openAddCorridorDialog(BuildContext context, bool isAr) {
    final admin = context.read<AdminProvider>();
    final fromAr = TextEditingController();
    final fromEn = TextEditingController();
    final toAr = TextEditingController();
    final toEn = TextEditingController();
    final munAr = TextEditingController(text: 'منطقة الرياض');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isAr ? 'إضافة محور أو منطقة جديدة' : 'Add New KSA Corridor'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: fromAr,
                  decoration: InputDecoration(
                    labelText: isAr ? 'من (بالعربية)' : 'From (Arabic)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fromEn,
                  decoration: InputDecoration(
                    labelText: isAr ? 'من (بالإنجليزية)' : 'From (English)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: toAr,
                  decoration: InputDecoration(
                    labelText: isAr ? 'إلى (بالعربية)' : 'To (Arabic)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: toEn,
                  decoration: InputDecoration(
                    labelText: isAr ? 'إلى (بالإنجليزية)' : 'To (English)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: munAr,
                  decoration: InputDecoration(
                    labelText: isAr ? 'المنطقة / الأمانة (مثل: منطقة الرياض، مكة المكرمة، الشرقية)' : 'Saudi Region / Province',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (fromAr.text.trim().isEmpty || toAr.text.trim().isEmpty) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'يرجى إدخال نقطة الانطلاق والوجهة'
                          : 'Please enter origin and destination',
                    ),
                    backgroundColor: AppColors.coral,
                  ),
                );
                return;
              }
              final prevErr = admin.lastError;
              admin.addCorridor(
                AdminCorridorNode(
                  id: 'cor_${DateTime.now().millisecondsSinceEpoch}',
                  fromCityAr: fromAr.text.trim(),
                  fromCityEn: fromEn.text.trim().isEmpty ? fromAr.text.trim() : fromEn.text.trim(),
                  toCityAr: toAr.text.trim(),
                  toCityEn: toEn.text.trim().isEmpty ? toAr.text.trim() : toEn.text.trim(),
                  municipalityAr: munAr.text.trim(),
                  municipalityEn: munAr.text.trim() == 'منطقة الرياض'
                      ? 'Riyadh Region'
                      : munAr.text.trim(),
                  status: 'active',
                  activeProviders: 0,
                  openRequests: 0,
                  conversionPct: 0.0,
                  avgEtaMin: 25,
                  incentiveMultiplier: 1.0,
                  dailyGmvQar: 0,
                ),
              );
              if (!admin.canSwitchRoleLocally) {
                await Future<void>.delayed(const Duration(milliseconds: 220));
              }
              if (!ctx.mounted) return;
              final err = admin.lastError;
              Navigator.of(ctx).pop();
              if (!context.mounted) return;
              if (err != null && err != prevErr) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(err),
                    backgroundColor: AppColors.coral,
                  ),
                );
                return;
              }
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  content: Text(
                    isAr
                        ? 'تم حفظ المحور الجديد بنجاح'
                        : 'New corridor saved & synced',
                  ),
                  backgroundColor: AppColors.teal,
                ),
              );
            },
            child: Text(isAr ? 'حفظ المحور' : 'Save Corridor'),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        fromAr.dispose();
        fromEn.dispose();
        toAr.dispose();
        toEn.dispose();
        munAr.dispose();
      });
    });
  }

  String _statusLabel(String st, bool isAr) {
    if (st == 'peak') return isAr ? 'ذروة عالية' : 'Peak';
    if (st == 'paused') return isAr ? 'متوقف مؤقتاً' : 'Paused';
    return isAr ? 'نشط' : 'Active';
  }

  Color _statusColor(String st) {
    if (st == 'peak') return AppColors.gold;
    if (st == 'paused') return AppColors.coral;
    return AppColors.teal;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final filtered = admin.corridors.where((c) {
      if (_statusFilter == 'all') return true;
      return c.status == _statusFilter;
    }).toList();

    final AdminCorridorNode? selectedCorridor = admin.corridors.isEmpty
        ? null
        : admin.corridors.firstWhere(
            (c) => c.id == admin.selectedCorridorId,
            orElse: () => admin.corridors.first,
          );
    const validCorridorStatuses = ['active', 'peak', 'paused'];
    final safeCorridorStatus = selectedCorridor != null &&
            validCorridorStatuses.contains(selectedCorridor.status)
        ? selectedCorridor.status
        : 'active';

    final routeEstimate = selectedCorridor != null
        ? GoogleMapsService.estimateRouteSync(
            selectedCorridor.fromCityAr,
            selectedCorridor.toCityAr,
          )
        : null;
    final routeOriginLat = routeEstimate?.originLat ?? _riyadhCenterLat;
    final routeOriginLng = routeEstimate?.originLng ?? _riyadhCenterLng;
    final routeDistKm = routeEstimate?.distanceKm ?? 0.0;
    final routeDurationMin = routeEstimate?.durationMinutes ?? selectedCorridor?.avgEtaMin ?? 0;
    final routeHighway = (routeEstimate != null
            ? (isAr ? routeEstimate.corridorHighwayAr : routeEstimate.corridorHighwayEn)
            : null) ??
        (isAr ? 'الرياض (المركز الوطني)' : 'Riyadh (KSA Center)');
    final markerSnapshot = _buildOperationalMarkers(admin, isAr);
    final isOpsLive = _vehicleMode == MashwarMapVehicleMode.opsLive;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'خريطة المحاور والمناطق النشطة (${admin.corridors.length} محور في السعودية)'
                          : 'Active KSA Corridors & Regions (${admin.corridors.length} Routes)',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'اختر أي محور من الجدول لعرض المسار كاملًا مع الزحمة الحية وتعديل حالة المحور أو معامل التحفيز.'
                          : 'Pick any corridor from the table to inspect its full live traffic route and tune status or boost rules.',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.add_road_rounded, size: 18),
                  label: Text(isAr ? 'إضافة محور جديد' : 'Add Corridor'),
                  onPressed: () => _openAddCorridorDialog(context, isAr),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Live Map + Corridor Selector Split
          if (selectedCorridor == null)
            AdminSectionCard(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.alt_route_rounded, size: 42, color: t.accentTeal),
                    const SizedBox(height: 12),
                    Text(
                      isAr
                          ? 'لا توجد محاور مسجلة بعد — اضغط "إضافة محور جديد" للبدء'
                          : 'No corridors configured yet — click "Add Corridor" to begin',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 960;
              final mapPanel = AdminSectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isOpsLive
                                ? (isAr
                                    ? 'خريطة العمليات الحية بالمملكة'
                                    : 'KSA Live Operations Fleet Map')
                                : selectedCorridor.routeLabel(isAr),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(selectedCorridor.status).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _statusLabel(selectedCorridor.status, isAr),
                            style: TextStyle(
                              color: _statusColor(selectedCorridor.status),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Real Live Operational Summary Counters
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.border),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _routeMetricPill(
                            t: t,
                            icon: Icons.directions_car_rounded,
                            label: isAr
                                ? '${markerSnapshot.ridesCount} رحلة'
                                : '${markerSnapshot.ridesCount} Rides',
                            color: t.isDark ? const Color(0xFF38BDF8) : AppColors.navy,
                          ),
                          _routeMetricPill(
                            t: t,
                            icon: Icons.inventory_2_rounded,
                            label: isAr
                                ? '${markerSnapshot.parcelsCount} طرد'
                                : '${markerSnapshot.parcelsCount} Parcels',
                            color: AdminThemeTokens.warmGold,
                          ),
                          _routeMetricPill(
                            t: t,
                            icon: Icons.local_shipping_rounded,
                            label: isAr
                                ? '${markerSnapshot.worksitesCount} توريد'
                                : '${markerSnapshot.worksitesCount} Supply',
                            color: AdminThemeTokens.saudiEmerald,
                          ),
                          _routeMetricPill(
                            t: t,
                            icon: Icons.warning_amber_rounded,
                            label: isAr
                                ? '${markerSnapshot.disputesCount} نزاع'
                                : '${markerSnapshot.disputesCount} Disputes',
                            color: AppColors.coral,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Instant Corridor Switcher Pills
                    if (admin.corridors.isNotEmpty) ...[
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: admin.corridors.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (ctx, idx) {
                            final c = admin.corridors[idx];
                            final isSel = !isOpsLive && selectedCorridor.id == c.id;
                            return AdminFilterPill(
                              label: c.routeLabel(isAr),
                              selected: isSel,
                              accentColor: AdminThemeTokens.saudiEmerald,
                              onTap: () {
                                admin.selectCorridor(c.id);
                                setState(() => _vehicleMode = MashwarMapVehicleMode.trip);
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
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
                        if (_useLiveMap) ...[
                          AdminFilterPill(
                            label: isAr ? 'العمليات الحية' : 'Live Ops',
                            icon: Icons.radar_rounded,
                            selected: _vehicleMode == MashwarMapVehicleMode.opsLive,
                            accentColor: AdminThemeTokens.saudiEmerald,
                            onTap: () => setState(() => _vehicleMode = MashwarMapVehicleMode.opsLive),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'معاينة المحور' : 'Inspect Route',
                            icon: Icons.alt_route_rounded,
                            selected: _vehicleMode == MashwarMapVehicleMode.trip,
                            onTap: () => setState(() => _vehicleMode = MashwarMapVehicleMode.trip),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'وضع التوريد' : 'Supply Route',
                            icon: Icons.local_shipping_rounded,
                            selected: _vehicleMode == MashwarMapVehicleMode.supply,
                            onTap: () => setState(() => _vehicleMode = MashwarMapVehicleMode.supply),
                          ),
                          AdminFilterPill(
                            label: isAr ? 'الزحمة الحية' : 'Traffic',
                            icon: Icons.traffic_rounded,
                            selected: _showTraffic,
                            accentColor: AdminThemeTokens.saudiEmerald,
                            onTap: () => setState(() => _showTraffic = !_showTraffic),
                          ),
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
                                            ? 'تم تحديث خريطة العمليات الحية (${markerSnapshot.markers.length} نقطة)'
                                            : 'Live ops map refreshed (${markerSnapshot.markers.length} markers)')
                                        : (isAr
                                            ? 'تم تحديث خريطة المحور (${selectedCorridor.routeLabel(true)})'
                                            : 'Corridor map refreshed (${selectedCorridor.routeLabel(false)})'),
                                  ),
                                  backgroundColor: AdminThemeTokens.saudiEmerald,
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                          ),
                          AdminFilterPill(
                            label: isAr ? 'ملء الشاشة' : 'Fullscreen',
                            icon: Icons.open_in_full_rounded,
                            selected: false,
                            onTap: () => openMashwarInAppMap(
                              context,
                              titleAr: isOpsLive
                                  ? 'خريطة العمليات الحية بالمملكة'
                                  : selectedCorridor.routeLabel(true),
                              titleEn: isOpsLive
                                  ? 'KSA Live Operations Map'
                                  : selectedCorridor.routeLabel(false),
                              origin: selectedCorridor.fromCityAr,
                              destination: selectedCorridor.toCityAr,
                              vehicleMode: _vehicleMode,
                              showTraffic: _showTraffic,
                              stylePreset: t.isDark
                                  ? MashwarMapStylePreset.night
                                  : MashwarMapStylePreset.standard,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Route Telemetry Pills (Origin -> Destination, Distance, Duration, Highway)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _routeMetricPill(
                          t: t,
                          icon: Icons.straighten_rounded,
                          label: '${routeDistKm.toStringAsFixed(0)} ${isAr ? "كم" : "km"}',
                          color: t.accentPrimary,
                        ),
                        _routeMetricPill(
                          t: t,
                          icon: Icons.schedule_rounded,
                          label: '$routeDurationMin ${isAr ? "دقيقة" : "min"}',
                          color: AdminThemeTokens.warmGold,
                        ),
                        _routeMetricPill(
                          t: t,
                          icon: Icons.alt_route_rounded,
                          label: routeHighway,
                          color: t.accentSaudiEmerald,
                        ),
                        _routeMetricPill(
                          t: t,
                          icon: Icons.location_on_rounded,
                          label: markerSnapshot.mappedHubs > 0
                              ? (isAr
                                  ? '${markerSnapshot.mappedHubs} مركز حي · ${markerSnapshot.mappedCorridors} محور'
                                  : '${markerSnapshot.mappedHubs} Live Hubs · ${markerSnapshot.mappedCorridors} Corridors')
                              : (isAr
                                  ? 'بانتظار إحداثيات المراكز'
                                  : 'No Mapped Hubs'),
                          color: markerSnapshot.mappedHubs > 0
                              ? AdminThemeTokens.saudiEmerald
                              : AppColors.coral,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 380,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _useLiveMap
                            ? MashwarEmbeddedGoogleMap(
                                key: ValueKey(
                                  isOpsLive
                                      ? 'admin_cor_ops_live_${_showTraffic}_$_mapRefreshNonce'
                                      : 'admin_cor_${selectedCorridor.id}_${selectedCorridor.fromCityAr}_${selectedCorridor.toCityAr}_${_vehicleMode.name}_${_showTraffic}_$_mapRefreshNonce',
                                ),
                                controller: _liveMapController,
                                operationalMarkers: markerSnapshot.markers,
                                origin: isOpsLive ? null : selectedCorridor.fromCityAr,
                                destination: isOpsLive ? null : selectedCorridor.toCityAr,
                                lat: isOpsLive ? _riyadhCenterLat : routeOriginLat,
                                lng: isOpsLive ? _riyadhCenterLng : routeOriginLng,
                                distanceKm: isOpsLive ? null : routeDistKm,
                                durationMinutes: isOpsLive ? null : routeDurationMin,
                                highwayName: isOpsLive ? null : routeHighway,
                                vehicleMode: _vehicleMode,
                                showTraffic: _showTraffic,
                                showNearbyCars: !isOpsLive,
                                stylePreset: t.isDark
                                    ? MashwarMapStylePreset.night
                                    : MashwarMapStylePreset.standard,
                                height: 380,
                                borderRadius: 14,
                              )
                            : _buildSaudiTacticalCanvas(
                                context: context,
                                t: t,
                                isAr: isAr,
                                admin: admin,
                                corridor: selectedCorridor,
                                distanceKm: routeDistKm,
                                durationMinutes: routeDurationMin,
                                highway: routeHighway,
                                originLat: routeOriginLat,
                                originLng: routeOriginLng,
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          isAr
                              ? 'تحفيز المنفذين: ${selectedCorridor.incentiveMultiplier.toStringAsFixed(2)}x'
                              : 'Provider Boost: ${selectedCorridor.incentiveMultiplier.toStringAsFixed(2)}x',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: Slider(
                            value: selectedCorridor.incentiveMultiplier.clamp(1.0, 1.5),
                            min: 1.0,
                            max: 1.5,
                            divisions: 10,
                            activeColor: AdminThemeTokens.saudiEmerald,
                            onChanged: (v) => admin.setCorridorIncentive(selectedCorridor.id, v),
                          ),
                        ),
                        DropdownButton<String>(
                          value: safeCorridorStatus,
                          items: validCorridorStatuses
                              .map((st) => DropdownMenuItem(value: st, child: Text(_statusLabel(st, isAr))))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              admin.setCorridorStatus(selectedCorridor.id, v);
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم تحديث حالة المحور إلى ${_statusLabel(v, true)}'
                                        : 'Corridor status set to ${_statusLabel(v, false)}',
                                  ),
                                  backgroundColor: _statusColor(v),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.coral,
                            side: BorderSide(color: AppColors.coral.withValues(alpha: 0.45)),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16),
                          label: Text(
                            isAr ? 'حذف المحور' : 'Delete',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          onPressed: () => _confirmDeleteCorridor(context, admin, selectedCorridor, isAr),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              final corridorsListPanel = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in [
                          (k: 'all', ar: 'الكل', en: 'All', count: admin.corridors.length),
                          (
                            k: 'peak',
                            ar: 'ذروة',
                            en: 'Peak',
                            count: admin.corridors.where((c) => c.status == 'peak').length,
                          ),
                          (
                            k: 'active',
                            ar: 'نشط',
                            en: 'Active',
                            count: admin.corridors.where((c) => c.status == 'active').length,
                          ),
                          (
                            k: 'paused',
                            ar: 'متوقف',
                            en: 'Paused',
                            count: admin.corridors.where((c) => c.status == 'paused').length,
                          ),
                        ])
                          AdminFilterPill(
                            label: isAr ? f.ar : f.en,
                            count: f.count,
                            selected: _statusFilter == f.k,
                            onTap: () => setState(() => _statusFilter = f.k),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AdminAdaptiveDataView<AdminCorridorNode>(
                      items: filtered,
                      minTableWidth: 640,
                      columns: [
                        DataColumn(label: Text(isAr ? 'المحور' : 'Corridor')),
                        DataColumn(label: Text(isAr ? 'منفذون' : 'Providers')),
                        DataColumn(label: Text(isAr ? 'التحويل' : 'Conv.')),
                        DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                        DataColumn(label: Text(isAr ? 'معاينة' : 'Inspect')),
                      ],
                      buildRow: (c) {
                        final col = _statusColor(c.status);
                        return DataRow(
                          selected: c.id == selectedCorridor.id,
                          cells: [
                            DataCell(
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.routeLabel(isAr), style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(
                                    isAr ? c.municipalityAr : c.municipalityEn,
                                    style: TextStyle(fontSize: 11, color: t.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(Text('${c.activeProviders} / ${c.openRequests}')),
                            DataCell(Text('${c.conversionPct.toStringAsFixed(0)}%', style: TextStyle(color: t.accentTeal, fontWeight: FontWeight.bold))),
                            DataCell(
                              InkWell(
                                onTap: () => _cycleCorridorStatus(context, admin, c, isAr),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: col.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _statusLabel(c.status, isAr),
                                    style: TextStyle(color: col, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      admin.selectCorridor(c.id);
                                      setState(() => _vehicleMode = MashwarMapVehicleMode.trip);
                                    },
                                    child: Text(isAr ? 'تتبع' : 'Focus'),
                                  ),
                                  IconButton(
                                    tooltip: isAr ? 'حذف المحور' : 'Delete Corridor',
                                    icon: const Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.coral),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _confirmDeleteCorridor(context, admin, c, isAr),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                      buildMobileCard: (ctx, c) {
                        final col = _statusColor(c.status);
                        final isSel = c.id == selectedCorridor.id;
                        return InkWell(
                          onTap: () => admin.selectCorridor(c.id),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isSel ? AppColors.teal.withValues(alpha: 0.10) : t.surfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isSel ? AppColors.teal : t.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        c.routeLabel(isAr),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () => _cycleCorridorStatus(context, admin, c, isAr),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: col.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          _statusLabel(c.status, isAr),
                                          style: TextStyle(color: col, fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                      icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.coral),
                                      onPressed: () => _confirmDeleteCorridor(context, admin, c, isAr),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${isAr ? c.municipalityAr : c.municipalityEn} · ${c.activeProviders} ${isAr ? "منفذ" : "providers"} · ${c.incentiveMultiplier.toStringAsFixed(2)}x',
                                  style: TextStyle(color: t.textSecondary, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );

              if (isStacked) {
                return Column(
                  children: [
                    mapPanel,
                    const SizedBox(height: 16),
                    corridorsListPanel,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: mapPanel),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: corridorsListPanel),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _routeMetricPill({
    required AdminThemeTokens t,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: t.isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.isDark ? Colors.white : color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaudiTacticalCanvas({
    required BuildContext context,
    required AdminThemeTokens t,
    required bool isAr,
    required AdminProvider admin,
    required AdminCorridorNode corridor,
    required double distanceKm,
    required int durationMinutes,
    required String highway,
    required double originLat,
    required double originLng,
  }) {
    const saudiHubs = [
      (ar: 'الرياض', en: 'Riyadh'),
      (ar: 'جدة', en: 'Jeddah'),
      (ar: 'الدمام', en: 'Dammam'),
      (ar: 'مكة', en: 'Makkah'),
      (ar: 'المدينة', en: 'Madinah'),
      (ar: 'الخبر', en: 'Khobar'),
      (ar: 'أبها', en: 'Abha'),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: t.isDark
              ? const [Color(0xFF061529), Color(0xFF0E2947)]
              : const [AdminThemeTokens.deepNavy, Color(0xFF12365E)],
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  isAr
                      ? 'المخطط التكتيكي لشبكة المملكة · المركز: الرياض (${originLat.toStringAsFixed(2)}, ${originLng.toStringAsFixed(2)})'
                      : 'KSA Tactical Network Canvas · Center: Riyadh (${originLat.toStringAsFixed(2)}, ${originLng.toStringAsFixed(2)})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AdminThemeTokens.saudiEmeraldBright,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _tacticalCityBadge(
                      isAr ? corridor.fromCityAr : corridor.fromCityEn,
                      AdminThemeTokens.saudiEmeraldBright,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              highway,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 3.5,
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
                            const SizedBox(height: 5),
                            Text(
                              '${distanceKm.toStringAsFixed(0)} ${isAr ? "كم" : "km"} · $durationMinutes ${isAr ? "دقيقة" : "min"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AdminThemeTokens.warmGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _tacticalCityBadge(
                      isAr ? corridor.toCityAr : corridor.toCityEn,
                      AdminThemeTokens.warmGold,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final hub in saudiHubs)
                ActionChip(
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.20)),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    isAr ? hub.ar : hub.en,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () {
                    final match = admin.corridors.where(
                      (c) =>
                          c.fromCityAr.contains(hub.ar) ||
                          c.toCityAr.contains(hub.ar),
                    );
                    if (match.isNotEmpty) {
                      admin.selectCorridor(match.first.id);
                    } else {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr ? 'المدينة السعودية: ${hub.ar}' : 'Saudi Hub: ${hub.en}',
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tacticalCityBadge(String city, Color color) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 116),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on_rounded, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              city,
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
}

class _HubMarkerAggregate {
  _HubMarkerAggregate({
    required this.hub,
    required this.corridorCount,
    required this.activeProviders,
    required this.openRequests,
    required this.status,
  });

  final MashwarGeoHubEntry hub;
  int corridorCount;
  int activeProviders;
  int openRequests;
  String status;
}
