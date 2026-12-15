import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_text_field.dart';
import '../../data/mock_data.dart';
import '../../data/models/location_item.dart';
import '../../data/repositories/app_repositories.dart';
import '../../data/repositories/contracts/i_maps_repository.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/admin_provider.dart';

class CitySearchModal extends StatefulWidget {
  const CitySearchModal({
    super.key,
    required this.title,
    this.initialValue,
  });

  final String title;
  final String? initialValue;

  @override
  State<CitySearchModal> createState() => _CitySearchModalState();
}

class _CitySearchModalState extends State<CitySearchModal> {
  final TextEditingController _searchController = TextEditingController();
  List<LocationItem> _baseLocations = MockData.locations;
  List<LocationItem> _filtered = MockData.locations;
  final Map<String, LocationSearchResult> _geoMetaByName = {};
  bool _showCustomMeetingPoint = false;
  bool _mergedAdminCorridors = false;
  int _searchSeq = 0;

  final TextEditingController _customPointController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _seedLocalGeoMeta();
    if (widget.initialValue != null && widget.initialValue!.trim().isNotEmpty) {
      _searchController.text = widget.initialValue!;
      _filterList(widget.initialValue!);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_mergedAdminCorridors) {
      _mergedAdminCorridors = true;
      _mergeActiveAdminCorridors();
    }
  }

  void _mergeActiveAdminCorridors() {
    AdminProvider? admin;
    try {
      admin = Provider.of<AdminProvider?>(context, listen: false);
    } catch (_) {
      admin = null;
    }
    if (admin == null || admin.corridors.isEmpty) return;

    final merged = <LocationItem>[...MockData.locations];
    final existingNames =
        merged.map((l) => l.name.trim().toLowerCase()).toSet();

    for (final corridor in admin.corridors) {
      if (corridor.status.toLowerCase() == 'paused') continue;
      final municipality = corridor.municipalityAr.trim().isNotEmpty
          ? corridor.municipalityAr.trim()
          : (corridor.municipalityEn.trim().isNotEmpty
              ? corridor.municipalityEn.trim()
              : 'السعودية');
      for (final city in [corridor.fromCityAr.trim(), corridor.toCityAr.trim()]) {
        if (city.isEmpty) continue;
        if (!existingNames.contains(city.toLowerCase())) {
          existingNames.add(city.toLowerCase());
          merged.add(
            LocationItem(
              name: city,
              region: municipality,
              typeLabel: corridor.status == 'peak' ? 'محور نشط' : 'مسار رفيقك',
            ),
          );
        }
      }
    }

    _baseLocations = merged;
    if (_searchController.text.trim().isEmpty) {
      _filtered = _baseLocations;
    } else {
      _filterList(_searchController.text);
    }
  }

  void _seedLocalGeoMeta() {
    for (final loc in MockData.locations) {
      final entry = GoogleMapsService.resolveHubEntry(loc.name);
      if (entry != null) {
        _geoMetaByName[loc.name] = LocationSearchResult(
          placeId: 'sa_${entry.id}',
          mainText: loc.name,
          secondaryText: entry.govAr,
          latitude: entry.lat,
          longitude: entry.lng,
          googleMapsPlaceUrl: GoogleMapsService.buildPlaceSearchUrl(
            entry.nameEn,
            lat: entry.lat,
            lng: entry.lng,
          ),
        );
      }
    }
  }

  bool _isSamePlace(LocationItem item, LocationSearchResult candidate) {
    final itemLower = item.name.trim().toLowerCase();
    final candLower = candidate.mainText.trim().toLowerCase();
    if (itemLower == candLower) return true;
    final itemEn =
        AppStrings.translateCity(item.name, isArabic: false).toLowerCase();
    if (itemEn == candLower) return true;
    final itemHub = GoogleMapsService.resolveHubEntry(item.name);
    final candHub = GoogleMapsService.resolveHubEntry(candidate.mainText);
    if (itemHub != null && candHub != null && itemHub.id == candHub.id) {
      return true;
    }
    return false;
  }

  void _filterList(String query) {
    final q = query.trim().toLowerCase();
    final seq = ++_searchSeq;

    if (q.isEmpty) {
      setState(() {
        _filtered = _baseLocations;
      });
      return;
    }

    final localMatches = _baseLocations.where((loc) {
      return loc.name.toLowerCase().contains(q) ||
          loc.region.toLowerCase().contains(q) ||
          AppStrings.translateCity(loc.name, isArabic: false)
              .toLowerCase()
              .contains(q) ||
          AppStrings.translateCity(loc.region, isArabic: false)
              .toLowerCase()
              .contains(q);
    }).toList();

    // Instant synchronous bilingual geo-catalog matches
    final syncCatalogMatches = GoogleMapsService.searchCatalogSync(query);
    final mergedSync = <LocationItem>[...localMatches];
    for (final r in syncCatalogMatches) {
      _geoMetaByName[r.mainText] = r;
      if (!mergedSync.any((m) => _isSamePlace(m, r))) {
        mergedSync.add(
          LocationItem(
            name: r.mainText,
            region: r.secondaryText,
            typeLabel: 'منطقة',
          ),
        );
      }
    }

    setState(() {
      _filtered = mergedSync;
    });

    // Async search via AppRepositories.instance.maps.searchLocations (Google Places API New + catalog)
    AppRepositories.instance.maps.searchLocations(query).then((results) {
      if (!mounted || seq != _searchSeq) return;
      final mergedAsync = <LocationItem>[...mergedSync];
      bool addedAny = false;
      for (final r in results) {
        _geoMetaByName[r.mainText] = r;
        if (!mergedAsync.any((m) => _isSamePlace(m, r))) {
          mergedAsync.add(
            LocationItem(
              name: r.mainText,
              region: r.secondaryText,
              typeLabel: 'مدينة',
            ),
          );
          addedAny = true;
        }
      }
      if (addedAny && mounted) {
        setState(() {
          _filtered = mergedAsync;
        });
      }
    }).catchError((_) {});
  }

  void _confirmTypedDestination() {
    final typed = _searchController.text.trim();
    if (typed.isNotEmpty) {
      Navigator.of(context).pop(typed);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _customPointController.dispose();
    super.dispose();
  }

  static const Color _canvas = Color(0xFFF4F7FB);
  static const Color _navy = Color(0xFF0A2240);
  static const Color _gold = Color(0xFFF5A524);
  static const Color _border = Color(0xFFDCE4EE);
  static const Color _emerald = Color(0xFF0D9488);
  static const Color _emeraldSoft = Color(0xFFEBF7F5);

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final typedQuery = _searchController.text.trim();

    if (_showCustomMeetingPoint) {
      return Scaffold(
        backgroundColor: _canvas,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _navy,
            ),
            onPressed: () => setState(() => _showCustomMeetingPoint = false),
          ),
          title: Text(
            isAr ? 'نقطة التقاء مخصصة' : 'Custom Meeting Point',
            style: AppTypography.title(color: _navy),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space16),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: _border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Text(
                    isAr
                        ? 'اكتب بالتفصيل نقطة الانطلاق أو الوصول التي تناسبك'
                        : 'Type the exact pickup or dropoff point that suits you',
                    style: AppTypography.bodySecondary(),
                  ),
                  const SizedBox(height: AppDimens.space16),
                  MashwarTextField(
                    controller: _customPointController,
                    label: isAr ? 'نقطة الالتقاء أو العنوان' : 'Meeting Spot',
                    hint: isAr
                        ? 'مثال: محطة المترو، المطار، بوابة المجمع'
                        : 'e.g. Metro station, Airport terminal, Mall gate',
                  ),
                  const Spacer(),
                  MashwarButton(
                    text: isAr ? 'تأكيد المكان' : 'Confirm Spot',
                    onPressed: () {
                      final custom = _customPointController.text.trim();
                      if (custom.isNotEmpty) {
                        Navigator.of(context).pop(custom);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            context.tr(widget.title),
            style: AppTypography.title(color: _navy),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: _navy),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Rounded-top Search & Any-City Direct Input Surface
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                border: Border(bottom: BorderSide(color: _border)),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppDimens.space16,
                4,
                AppDimens.space16,
                14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: _border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  TextField(
                    key: const ValueKey('city_search_input'),
                    controller: _searchController,
                    textInputAction: TextInputAction.done,
                    onChanged: _filterList,
                    onSubmitted: (_) => _confirmTypedDestination(),
                    style: AppTypography.body(color: _navy).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: _canvas,
                      hintText: isAr
                          ? 'اكتب أي مدينة، مطار، أو وجهة للتأكيد الفوري...'
                          : 'Type any city, airport, or destination...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: _navy,
                      ),
                      suffixIcon: typedQuery.isNotEmpty
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: isAr ? 'مسح' : 'Clear',
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 18,
                                    color: _navy,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    _filterList('');
                                  },
                                ),
                                IconButton(
                                  key: const ValueKey('city_search_submit_icon'),
                                  tooltip: isAr ? 'تأكيد' : 'Confirm',
                                  icon: const Icon(
                                    Icons.arrow_circle_right_rounded,
                                    color: _emerald,
                                    size: 22,
                                  ),
                                  onPressed: _confirmTypedDestination,
                                ),
                              ],
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: _border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: _navy,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                  if (typedQuery.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Material(
                      color: _emeraldSoft,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        key: const ValueKey('city_confirm_custom_btn'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: _confirmTypedDestination,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _emerald.withValues(alpha: 0.38),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                color: _emerald,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'استخدم "$typedQuery" كوجهة مباشرة'
                                          : 'Use "$typedQuery" directly',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.body(
                                        color: _navy,
                                      ).copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      isAr
                                          ? 'تأكيد فوري لأي مدينة أو نقطة التقاء بنقرة واحدة'
                                          : '1-tap confirm custom city or destination',
                                      style: AppTypography.label(
                                        color: _emerald,
                                      ).copyWith(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('city_preview_typed_gmaps_btn'),
                                tooltip: isAr
                                    ? 'معاينة على الخريطة داخل التطبيق'
                                    : 'Preview on In-App Map',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.map_rounded,
                                  color: _emerald,
                                  size: 19,
                                ),
                                onPressed: () async {
                                  final picked = await openMashwarMapPicker(
                                    context,
                                    initialLocation: typedQuery,
                                    enableGps: true,
                                    pickMode: MashwarMapPickMode.origin,
                                    titleAr: typedQuery,
                                    titleEn: typedQuery,
                                  );
                                  if (picked != null && mounted) {
                                    Navigator.of(context).pop(
                                      picked.localizedLabel(isArabic: isAr),
                                    );
                                  }
                                },
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: _navy,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Quick Transit, Airport & Hub Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildLandmarkChip(
                          isAr
                              ? 'محطة ساسكو (SASCO)'
                              : 'SASCO Petrol Station',
                          Icons.local_gas_station_outlined,
                        ),
                        const SizedBox(width: 8),
                        _buildLandmarkChip(
                          isAr
                              ? 'محطة مترو الرياض'
                              : 'Riyadh Metro Station',
                          Icons.directions_subway_outlined,
                        ),
                        const SizedBox(width: 8),
                        _buildLandmarkChip(
                          isAr
                              ? 'مطار الملك خالد الدولي'
                              : 'King Khalid Int\'l Airport',
                          Icons.flight_takeoff_rounded,
                        ),
                        const SizedBox(width: 8),
                        _buildLandmarkChip(
                          isAr ? 'جامعة الملك سعود' : 'King Saud University',
                          Icons.school_outlined,
                        ),
                        const SizedBox(width: 8),
                        _buildLandmarkChip(
                          isAr ? 'المدينة الصناعية الثانية' : '2nd Industrial City',
                          Icons.precision_manufacturing_outlined,
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          key: const ValueKey('city_other_custom_chip'),
                          avatar: const Icon(
                            Icons.add_location_alt_outlined,
                            size: 16,
                            color: _emerald,
                          ),
                          label: Text(
                            isAr ? 'أخرى (مكان مخصص)' : 'Other (Custom)',
                            style: AppTypography.label(color: _navy)
                                .copyWith(fontWeight: FontWeight.w800),
                          ),
                          backgroundColor: _emeraldSoft,
                          side: BorderSide(
                            color: _emerald.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          onPressed: () =>
                              setState(() => _showCustomMeetingPoint = true),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Quick Live GPS, Pick on Map & Custom Meeting Point
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        key: const ValueKey('city_use_current_location_tile'),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: _navy,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.my_location_rounded,
                            color: _gold,
                            size: 19,
                          ),
                        ),
                        title: Text(
                          isAr ? 'استخدم موقعي الحالي' : 'Use Current Location',
                          style: AppTypography.body(color: _navy)
                              .copyWith(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          isAr
                              ? 'تحديد موقعك المباشر عبر GPS على خريطة رفيقك'
                              : 'Locate your live GPS position on RAFEEQAK Map',
                          style: AppTypography.label(color: _emerald),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: _navy,
                        ),
                        onTap: () async {
                          final picked = await openMashwarMapPicker(
                            context,
                            initialLocation: _searchController.text.trim().isNotEmpty
                                ? _searchController.text.trim()
                                : null,
                            enableGps: true,
                            pickMode: MashwarMapPickMode.origin,
                            titleAr: 'تحديد موقعي الحالي',
                            titleEn: 'Use My Current Location',
                          );
                          if (picked != null && mounted) {
                            Navigator.of(context).pop(
                              picked.localizedLabel(isArabic: isAr),
                            );
                          }
                        },
                      ),
                      const Divider(height: 1, color: _border),
                      ListTile(
                        key: const ValueKey('city_pick_on_map_tile'),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: _emeraldSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.pin_drop_rounded,
                            color: _emerald,
                            size: 19,
                          ),
                        ),
                        title: Text(
                          isAr ? 'اختر على الخريطة' : 'Pick on Map',
                          style: AppTypography.body(color: _navy)
                              .copyWith(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          isAr
                              ? 'اضغط أو اسحب الدبوس لتحديد أي نقطة بدقة'
                              : 'Tap or drag the pin to select any spot',
                          style: AppTypography.label(color: _emerald),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: _navy,
                        ),
                        onTap: () async {
                          final picked = await openMashwarMapPicker(
                            context,
                            initialLocation: _searchController.text.trim().isNotEmpty
                                ? _searchController.text.trim()
                                : null,
                            enableGps: true,
                            pickMode: MashwarMapPickMode.destination,
                            titleAr: 'اختر الموقع على الخريطة',
                            titleEn: 'Pick Location on Map',
                          );
                          if (picked != null && mounted) {
                            Navigator.of(context).pop(
                              picked.localizedLabel(isArabic: isAr),
                            );
                          }
                        },
                      ),
                      const Divider(height: 1, color: _border),
                      ListTile(
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _gold.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_location_alt_outlined,
                            color: Color(0xFFD98A0F),
                            size: 19,
                          ),
                        ),
                        title: Text(
                          isAr ? 'نقطة التقاء مخصصة' : 'Custom Meeting Point',
                          style: AppTypography.body(color: _navy)
                              .copyWith(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          isAr
                              ? 'حدد شارعاً أو معلماً مميزاً أو بوابة'
                              : 'Specify landmark, street, or gate',
                          style: AppTypography.label(),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: _navy,
                        ),
                        onTap: () =>
                            setState(() => _showCustomMeetingPoint = true),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Section Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      typedQuery.isEmpty
                          ? (isAr
                              ? 'المدن والمحاور السريعة'
                              : 'Suggested Cities & Hubs')
                          : (isAr
                              ? 'نتائج البحث الجغرافي (${_filtered.length})'
                              : 'Matching Locations (${_filtered.length})'),
                      style: AppTypography.label(color: AppColors.textSecondary)
                          .copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.pin_drop_outlined,
                        size: 13,
                        color: AppColors.teal,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAr ? 'دليل السعودية والخليج' : 'Saudi Arabia & GCC Directory',
                        style: AppTypography.label(color: AppColors.teal)
                            .copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Autocomplete Results List
            Expanded(
              child: _filtered.isEmpty && typedQuery.isNotEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimens.space24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.public_rounded,
                              size: 40,
                              color: AppColors.cobalt,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isAr
                                  ? 'اضغط لتأكيد "$typedQuery" كوجهة مخصصة'
                                  : 'Tap below to confirm "$typedQuery"',
                              textAlign: TextAlign.center,
                              style: AppTypography.body(color: AppColors.navy)
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            MashwarButton(
                              text: isAr
                                  ? 'تأكيد "$typedQuery"'
                                  : 'Confirm "$typedQuery"',
                              onPressed: _confirmTypedDestination,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Material(
                      color: Colors.white,
                      child: ListView.separated(
                        itemCount: _filtered.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: AppColors.slateBorder,
                        ),
                        itemBuilder: (context, index) {
                          final item = _filtered[index];
                          final meta = _geoMetaByName[item.name];
                          final coords = (meta?.latitude != null &&
                                  meta?.longitude != null)
                              ? (lat: meta!.latitude!, lng: meta.longitude!)
                              : GoogleMapsService.resolveCoordinates(item.name);
                          final localizedName = context.trCity(item.name);
                          final localizedRegion = context.trCity(item.region);
                          final localizedType = context.tr(item.typeLabel);

                          return ListTile(
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: coords != null
                                    ? AppColors.tealSurface
                                    : AppColors.slateBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                item.isRecent
                                    ? Icons.history_rounded
                                    : (coords != null
                                        ? Icons.pin_drop_rounded
                                        : Icons.location_on_outlined),
                                color: coords != null
                                    ? AppColors.teal
                                    : AppColors.cobalt,
                                size: 19,
                              ),
                            ),
                            title: Text(
                              localizedName,
                              style: AppTypography.body()
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '$localizedRegion · $localizedType',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: IconButton(
                              key: ValueKey('city_preview_gmaps_$index'),
                              tooltip: isAr
                                  ? 'معاينة وتعديل على الخريطة'
                                  : 'Preview & Pick on Map',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.map_rounded,
                                size: 19,
                                color: AppColors.teal,
                              ),
                              onPressed: () async {
                                final picked = await openMashwarMapPicker(
                                  context,
                                  initialLocation: item.name,
                                  lat: coords?.lat,
                                  lng: coords?.lng,
                                  enableGps: true,
                                  pickMode: MashwarMapPickMode.origin,
                                  titleAr: localizedName,
                                  titleEn: localizedName,
                                );
                                if (picked != null && mounted) {
                                  Navigator.of(context).pop(
                                    picked.localizedLabel(isArabic: isAr),
                                  );
                                }
                              },
                            ),
                            onTap: () => Navigator.of(context).pop(item.name),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandmarkChip(String label, IconData icon) {
    return ActionChip(
      avatar: Icon(icon, size: 15, color: _navy),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: _navy,
        ),
      ),
      backgroundColor: _canvas,
      side: const BorderSide(color: _border, width: 1.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: () => Navigator.of(context).pop(label),
    );
  }
}
