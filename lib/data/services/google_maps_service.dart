import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../repositories/contracts/i_maps_repository.dart';

/// Service/vehicle presentation mode for the in-app MASHWAR interactive live map.
enum MashwarMapVehicleMode {
  trip,
  parcel,
  supply,
  place,
  opsLive;

  /// Canonical query parameter value consumed by `web/maps/mashwar_live_map.html`.
  String get queryValue {
    switch (this) {
      case MashwarMapVehicleMode.trip:
        return 'trip';
      case MashwarMapVehicleMode.parcel:
        return 'parcel';
      case MashwarMapVehicleMode.supply:
        return 'supply';
      case MashwarMapVehicleMode.place:
        return 'place';
      case MashwarMapVehicleMode.opsLive:
        return 'ops_live';
    }
  }
}

/// Switchable map tile style preset for the in-app MASHWAR live map.
enum MashwarMapStylePreset {
  standard,
  mashwarLight,
  satellite,
  night;

  /// Canonical query parameter value consumed by `web/maps/mashwar_live_map.html`.
  String get queryValue {
    switch (this) {
      case MashwarMapStylePreset.standard:
        return 'standard';
      case MashwarMapStylePreset.mashwarLight:
        return 'light';
      case MashwarMapStylePreset.satellite:
        return 'satellite';
      case MashwarMapStylePreset.night:
        return 'night';
    }
  }
}

/// Interactive pin-picking mode for `web/maps/mashwar_live_map.html`.
enum MashwarMapPickMode { none, origin, destination, both }

/// Immutable location picked by tapping or dragging a pin on the live map.
class MashwarPickedLocation {
  final String target; // 'origin' | 'destination' | 'point'
  final double lat;
  final double lng;
  final String labelAr;
  final String labelEn;
  final String municipality;

  const MashwarPickedLocation({
    required this.target,
    required this.lat,
    required this.lng,
    required this.labelAr,
    required this.labelEn,
    this.municipality = '',
  });

  String localizedLabel({required bool isArabic}) {
    final primary = isArabic ? labelAr.trim() : labelEn.trim();
    if (primary.isNotEmpty) return primary;
    final fallback = isArabic ? labelEn.trim() : labelAr.trim();
    if (fallback.isNotEmpty) return fallback;
    return isArabic ? 'الرياض' : 'Riyadh';
  }

  static MashwarPickedLocation? fromMap(Map<Object?, Object?> raw) {
    final latNum = raw['lat'];
    final lngNum = raw['lng'];
    if (latNum is! num || lngNum is! num) return null;
    final lat = latNum.toDouble();
    final lng = lngNum.toDouble();
    if (!lat.isFinite || !lng.isFinite) return null;
    final target = (raw['target'] ?? 'point').toString().trim();
    final labelAr = (raw['labelAr'] ?? '').toString().trim();
    final labelEn = (raw['labelEn'] ?? '').toString().trim();
    final municipality = (raw['municipality'] ?? '').toString().trim();
    return MashwarPickedLocation(
      target: target.isEmpty ? 'point' : target,
      lat: lat,
      lng: lng,
      labelAr: labelAr.isNotEmpty ? labelAr : labelEn,
      labelEn: labelEn.isNotEmpty ? labelEn : labelAr,
      municipality: municipality,
    );
  }
}

/// Immutable real-time GPS position & heading fix emitted by the live map.
class MashwarGpsPosition {
  final double lat;
  final double lng;
  final double accuracyM;
  final double? headingDeg;
  final double? speedMps;
  final String status; // 'tracking' | 'denied' | 'unavailable'

  const MashwarGpsPosition({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    this.headingDeg,
    this.speedMps,
    required this.status,
  });

  bool get isTracking => status == 'tracking';

  static MashwarGpsPosition? fromMap(Map<Object?, Object?> raw) {
    final latNum = raw['lat'];
    final lngNum = raw['lng'];
    if (latNum is! num || lngNum is! num) return null;
    final accNum = raw['accuracyM'];
    final headNum = raw['headingDeg'];
    final speedNum = raw['speedMps'];
    final status = (raw['status'] ?? 'unavailable').toString().trim();
    return MashwarGpsPosition(
      lat: latNum.toDouble(),
      lng: lngNum.toDouble(),
      accuracyM: accNum is num ? accNum.toDouble() : 0.0,
      headingDeg: headNum is num ? headNum.toDouble() : null,
      speedMps: speedNum is num ? speedNum.toDouble() : null,
      status: status.isEmpty ? 'unavailable' : status,
    );
  }
}

/// Immutable live route telemetry & turn-by-turn maneuver update emitted by OSRM.
class MashwarLiveRouteUpdate {
  final double distKm;
  final int etaMin;
  final String nextStepAr;
  final String nextStepEn;
  final String trafficLevel; // 'clear' | 'moderate' | 'heavy'

  const MashwarLiveRouteUpdate({
    required this.distKm,
    required this.etaMin,
    required this.nextStepAr,
    required this.nextStepEn,
    this.trafficLevel = 'clear',
  });

  String localizedNextStep({required bool isArabic}) =>
      isArabic ? nextStepAr : nextStepEn;

  static MashwarLiveRouteUpdate? fromMap(Map<Object?, Object?> raw) {
    final distNum = raw['distKm'];
    final etaNum = raw['etaMin'];
    if (distNum is! num || etaNum is! num) return null;
    final nextStepAr = (raw['nextStepAr'] ?? '').toString().trim();
    final nextStepEn = (raw['nextStepEn'] ?? '').toString().trim();
    final trafficLevel = (raw['trafficLevel'] ?? 'clear').toString().trim();
    return MashwarLiveRouteUpdate(
      distKm: distNum.toDouble(),
      etaMin: etaNum.round(),
      nextStepAr: nextStepAr,
      nextStepEn: nextStepEn,
      trafficLevel: trafficLevel.isEmpty ? 'clear' : trafficLevel,
    );
  }
}

/// Structured bilingual geo-hub entry for instant Saudi Arabia (KSA) & GCC resolution.
class MashwarGeoHubEntry {
  final String id;
  final String nameAr;
  final String nameEn;
  final String govAr;
  final String govEn;
  final double lat;
  final double lng;
  final String zoneCode; // riyadh | central | industrial | airport | west_hijaz | madinah | east | qassim | south | north | gcc
  final List<String> aliases;

  const MashwarGeoHubEntry({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.govAr,
    required this.govEn,
    required this.lat,
    required this.lng,
    required this.zoneCode,
    this.aliases = const [],
  });
}

/// Google Maps Platform service providing Places API (New) Autocomplete,
/// Routes API v2 Directions, Geocoding API, Cross-Platform Maps URLs,
/// compile-time + SharedPreferences runtime API key management, and an
/// accurate bilingual Qatar & GCC geo-engine fallback.
///
/// Official API references:
/// - Places API (New): https://developers.google.com/maps/documentation/places/web-service/op-overview?utm_campaign=gmp_git_agentskills_v1
/// - Routes API v2: https://developers.google.com/maps/documentation/routes/compute_route_directions?utm_campaign=gmp_git_agentskills_v1
/// - Maps URLs: https://developers.google.com/maps/documentation/urls/get-started?utm_campaign=gmp_git_agentskills_v1
class GoogleMapsService {
  static const String runtimeApiKeyPrefsKey = 'mashwar_google_maps_api_key';
  static const String _solutionAttributionId = 'gmp_git_agentskills_v1';
  static const String _compileTimeApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  static String _runtimeApiKey = '';
  static bool _runtimeKeyLoaded = false;

  final String? _explicitApiKey;
  final http.Client _client;

  GoogleMapsService({
    String? apiKey,
    http.Client? client,
  })  : _explicitApiKey = apiKey,
        _client = client ?? http.Client();

  /// Active API key resolved in priority order:
  /// 1) Explicit constructor override (for unit tests),
  /// 2) Runtime user-configured key persisted in SharedPreferences,
  /// 3) Compile-time `--dart-define=GOOGLE_MAPS_API_KEY=...`.
  String get apiKey {
    if (_explicitApiKey != null && _explicitApiKey!.trim().isNotEmpty) {
      return _explicitApiKey!.trim();
    }
    if (_runtimeApiKey.trim().isNotEmpty) {
      return _runtimeApiKey.trim();
    }
    return _compileTimeApiKey.trim();
  }

  /// Whether a compile-time or runtime Google Maps API key is currently active.
  bool get hasConfiguredApiKey => apiKey.isNotEmpty;

  static bool get hasActiveApiKey =>
      _runtimeApiKey.trim().isNotEmpty || _compileTimeApiKey.trim().isNotEmpty;

  static bool get hasCompileTimeApiKey => _compileTimeApiKey.trim().isNotEmpty;

  static bool get hasRuntimeApiKey => _runtimeApiKey.trim().isNotEmpty;

  static String get runtimeApiKey => _runtimeApiKey;

  /// Safe masked preview (never exposes full secret key in UI/logs).
  static String get maskedActiveApiKey {
    final active = _runtimeApiKey.trim().isNotEmpty
        ? _runtimeApiKey.trim()
        : _compileTimeApiKey.trim();
    if (active.isEmpty) return '';
    if (active.length <= 8) return '••••${active.substring(active.length - 2)}';
    return '${active.substring(0, 4)}••••••••${active.substring(active.length - 4)}';
  }

  /// Loads any persisted runtime API key from SharedPreferences with a strict
  /// 120ms timeout guard so widget tests never hang.
  static Future<String> loadRuntimeApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 120));
      final saved = prefs.getString(runtimeApiKeyPrefsKey)?.trim() ?? '';
      _runtimeApiKey = saved;
    } catch (_) {
      // Safe no-op in headless widget test sandboxes without SharedPreferences mock
    } finally {
      _runtimeKeyLoaded = true;
    }
    return _runtimeApiKey;
  }

  /// Saves a runtime Google Maps API key in memory and SharedPreferences.
  static Future<void> setRuntimeApiKey(String key) async {
    final trimmed = key.trim();
    _runtimeApiKey = trimmed;
    _runtimeKeyLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 120));
      if (trimmed.isEmpty) {
        await prefs
            .remove(runtimeApiKeyPrefsKey)
            .timeout(const Duration(milliseconds: 120));
      } else {
        await prefs
            .setString(runtimeApiKeyPrefsKey, trimmed)
            .timeout(const Duration(milliseconds: 120));
      }
    } catch (_) {
      // In-memory key remains active for the session even if storage times out
    }
  }

  /// Clears any runtime-configured Google Maps API key.
  static Future<void> clearRuntimeApiKey() async {
    _runtimeApiKey = '';
    _runtimeKeyLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 120));
      await prefs
          .remove(runtimeApiKeyPrefsKey)
          .timeout(const Duration(milliseconds: 120));
    } catch (_) {}
  }

  Future<void> _ensureRuntimeKeyInitialized() async {
    if (!_runtimeKeyLoaded &&
        (_explicitApiKey == null || _explicitApiKey!.isEmpty)) {
      await loadRuntimeApiKey();
    }
  }

  static String get _activeApiKey => _runtimeApiKey.trim().isNotEmpty
      ? _runtimeApiKey.trim()
      : _compileTimeApiKey.trim();

  static ({double lat, double lng})? _parseLatLngText(String raw) {
    final match = RegExp(
      r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
    ).firstMatch(raw);
    if (match == null) return null;
    final parsedLat = double.tryParse(match.group(1)!);
    final parsedLng = double.tryParse(match.group(2)!);
    if (parsedLat == null || parsedLng == null) return null;
    return (lat: parsedLat, lng: parsedLng);
  }

  static String _resolveDisplayHubLabel(
    String raw,
    MashwarGeoHubEntry? hub, {
    required bool isArabic,
  }) {
    final trimmed = raw.trim();
    if (hub != null) {
      if (trimmed.isEmpty) {
        return isArabic ? hub.nameAr : hub.nameEn;
      }
      final rawIsAr = _containsArabic(trimmed);
      if (rawIsAr == isArabic) {
        return trimmed;
      }
      // Match localized catalog label when script differs from active UI language
      final norm = _normalizeSearchToken(trimmed);
      if (norm == _normalizeSearchToken(hub.nameAr) ||
          norm == _normalizeSearchToken(hub.nameEn) ||
          hub.aliases.any((a) => _normalizeSearchToken(a) == norm)) {
        return isArabic ? hub.nameAr : hub.nameEn;
      }
      return trimmed;
    }
    if (trimmed.isNotEmpty) return trimmed;
    return isArabic ? 'الرياض' : 'Riyadh';
  }

  /// Builds the relative URL to the self-contained MASHWAR live GPS & routing
  /// map engine (`web/maps/mashwar_live_map.html`) with resolved coordinates,
  /// route telemetry, vehicle mode, tile style preset, GPS mode, interactive
  /// pin picker mode, turn-by-turn navigation HUD, and postMessage channel ID.
  static String buildLiveMapUrl({
    String? origin,
    String? destination,
    String? stopover,
    String? placeQuery,
    double? lat,
    double? lng,
    MashwarMapVehicleMode mode = MashwarMapVehicleMode.trip,
    MashwarMapStylePreset style = MashwarMapStylePreset.standard,
    bool showTraffic = true,
    bool isArabic = true,
    double? distanceKm,
    int? durationMinutes,
    String? highwayName,
    bool showNearbyCars = true,
    bool enableGps = false,
    String? gpsMode,
    MashwarMapPickMode pickMode = MashwarMapPickMode.none,
    bool navigationMode = false,
    String? channelId,
  }) {
    final cleanOrigin = origin?.trim() ?? '';
    final cleanDest = destination?.trim() ?? '';
    final cleanStop = stopover?.trim() ?? '';
    final cleanPlace = placeQuery?.trim() ?? '';
    final cleanChannel = channelId?.trim() ?? '';

    final params = <String, String>{
      'style': style.queryValue,
      'traffic': showTraffic ? '1' : '0',
      'lang': isArabic ? 'ar' : 'en',
      'nearby': showNearbyCars ? '1' : '0',
      'gps': (gpsMode != null && gpsMode.trim().isNotEmpty)
          ? gpsMode.trim()
          : (enableGps ? 'auto' : 'on_demand'),
      'pick': pickMode.name,
      'nav': navigationMode ? '1' : '0',
      if (cleanChannel.isNotEmpty) 'ch': cleanChannel,
    };

    if (mode == MashwarMapVehicleMode.opsLive) {
      params['mode'] = mode.queryValue;
      params['nearby'] = '0';
      params['fromLat'] = (lat ?? 24.7136).toStringAsFixed(5);
      params['fromLng'] = (lng ?? 46.6753).toStringAsFixed(5);
      params['fromName'] = isArabic ? 'المملكة العربية السعودية' : 'Saudi Arabia';
      final query = Uri(queryParameters: params).query;
      return 'maps/mashwar_live_map.html?$query';
    }

    final bool wantsRoute =
        mode != MashwarMapVehicleMode.place &&
        cleanOrigin.isNotEmpty &&
        cleanDest.isNotEmpty;

    if (wantsRoute) {
      final origHub = resolveHubEntry(cleanOrigin);
      final destHub = resolveHubEntry(cleanDest);
      final origCoordText = _parseLatLngText(cleanOrigin);
      final destCoordText = _parseLatLngText(cleanDest);

      final oLat = origHub?.lat ?? origCoordText?.lat ?? 24.7136;
      final oLng = origHub?.lng ?? origCoordText?.lng ?? 46.6753;
      final dLat = destHub?.lat ?? destCoordText?.lat ?? 21.4858;
      final dLng = destHub?.lng ?? destCoordText?.lng ?? 39.1925;

      final identicalCoords =
          (oLat - dLat).abs() < 0.00025 && (oLng - dLng).abs() < 0.00025;

      if (!identicalCoords) {
        final est = estimateRouteSync(cleanOrigin, cleanDest);
        final resolvedDist = distanceKm ?? est.distanceKm;
        final resolvedEta = durationMinutes ?? est.durationMinutes;
        final resolvedHwy = (highwayName != null && highwayName.trim().isNotEmpty)
            ? highwayName.trim()
            : est.corridorHighway(isArabic: isArabic);

        params['mode'] = mode.name;
        params['fromLat'] = oLat.toStringAsFixed(5);
        params['fromLng'] = oLng.toStringAsFixed(5);
        params['fromName'] = _resolveDisplayHubLabel(
          cleanOrigin,
          origHub,
          isArabic: isArabic,
        );
        params['toLat'] = dLat.toStringAsFixed(5);
        params['toLng'] = dLng.toStringAsFixed(5);
        params['toName'] = _resolveDisplayHubLabel(
          cleanDest,
          destHub,
          isArabic: isArabic,
        );
        params['dist'] = resolvedDist.round().toString();
        params['eta'] = resolvedEta.toString();
        if (resolvedHwy.isNotEmpty) {
          params['hwy'] = resolvedHwy;
        }

        if (cleanStop.isNotEmpty) {
          final stopHub = resolveHubEntry(cleanStop);
          final stopCoordText = _parseLatLngText(cleanStop);
          final sLat = stopHub?.lat ?? stopCoordText?.lat;
          final sLng = stopHub?.lng ?? stopCoordText?.lng;
          if (sLat != null && sLng != null) {
            params['stopLat'] = sLat.toStringAsFixed(5);
            params['stopLng'] = sLng.toStringAsFixed(5);
            params['stopName'] = _resolveDisplayHubLabel(
              cleanStop,
              stopHub,
              isArabic: isArabic,
            );
          }
        }

        final query = Uri(queryParameters: params).query;
        return 'maps/mashwar_live_map.html?$query';
      }
    }

    // Single place preview (or route whose endpoints resolve to the same hub)
    final effectiveLabel = cleanPlace.isNotEmpty
        ? cleanPlace
        : (cleanOrigin.isNotEmpty
            ? cleanOrigin
            : (cleanDest.isNotEmpty ? cleanDest : (isArabic ? 'الرياض' : 'Riyadh')));
    final placeHub = resolveHubEntry(effectiveLabel);
    final placeCoordText = _parseLatLngText(effectiveLabel);

    final pLat = lat ?? placeHub?.lat ?? placeCoordText?.lat ?? 24.7136;
    final pLng = lng ?? placeHub?.lng ?? placeCoordText?.lng ?? 46.6753;
    final pLabel = _resolveDisplayHubLabel(
      effectiveLabel,
      placeHub,
      isArabic: isArabic,
    );

    params['mode'] = MashwarMapVehicleMode.place.name;
    params['fromLat'] = pLat.toStringAsFixed(5);
    params['fromLng'] = pLng.toStringAsFixed(5);
    params['fromName'] = pLabel;

    final query = Uri(queryParameters: params).query;
    return 'maps/mashwar_live_map.html?$query';
  }

  static String _resolveEmbeddedLocationParam(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final hub = resolveHubEntry(trimmed);
    if (hub != null) {
      return '${hub.lat.toStringAsFixed(5)},${hub.lng.toStringAsFixed(5)}';
    }
    final isLatLng = RegExp(
      r'^\s*-?\d+(?:\.\d+)?\s*,\s*-?\d+(?:\.\d+)?\s*$',
    ).hasMatch(trimmed);
    if (isLatLng) {
      return trimmed.replaceAll(' ', '');
    }
    return _qualifyPlaceQuery(trimmed);
  }

  /// Builds a real interactive in-app Google Maps embed URL for a driving route
  /// between [origin] and [destination] (with optional [stopover]).
  ///
  /// - When an active Google Maps API key is configured, uses the official
  ///   Google Maps Embed API v1 (`/maps/embed/v1/directions`).
  /// - Otherwise uses Google Maps classic embed (`output=embed`), which renders
  ///   immediately inside an in-app iframe with zero API key required.
  /// - If either endpoint is empty or both resolve to the same hub, falls back
  ///   to [buildEmbeddedPlaceUrl] centered on the available hub.
  static String buildEmbeddedRouteUrl({
    required String origin,
    required String destination,
    String? stopover,
    bool isArabic = true,
    bool satellite = false,
    int zoom = 11,
  }) {
    final cleanOrigin = origin.trim();
    final cleanDest = destination.trim();

    if (cleanOrigin.isEmpty && cleanDest.isEmpty) {
      return buildEmbeddedPlaceUrl(
        query: 'Riyadh',
        isArabic: isArabic,
        satellite: satellite,
        zoom: zoom,
      );
    }
    if (cleanOrigin.isEmpty) {
      return buildEmbeddedPlaceUrl(
        query: cleanDest,
        isArabic: isArabic,
        satellite: satellite,
        zoom: zoom,
      );
    }
    if (cleanDest.isEmpty) {
      return buildEmbeddedPlaceUrl(
        query: cleanOrigin,
        isArabic: isArabic,
        satellite: satellite,
        zoom: zoom,
      );
    }

    final resolvedOrigin = _resolveEmbeddedLocationParam(cleanOrigin);
    final resolvedDest = _resolveEmbeddedLocationParam(cleanDest);
    if (resolvedOrigin == resolvedDest ||
        cleanOrigin.toLowerCase() == cleanDest.toLowerCase()) {
      return buildEmbeddedPlaceUrl(
        query: cleanOrigin,
        isArabic: isArabic,
        satellite: satellite,
        zoom: zoom,
      );
    }

    final cleanStopover = stopover?.trim() ?? '';
    final resolvedStopover = cleanStopover.isNotEmpty
        ? _resolveEmbeddedLocationParam(cleanStopover)
        : '';

    if (hasActiveApiKey) {
      final params = <String, String>{
        'key': _activeApiKey,
        'origin': resolvedOrigin,
        'destination': resolvedDest,
        'mode': 'driving',
        'maptype': satellite ? 'satellite' : 'roadmap',
        'language': isArabic ? 'ar' : 'en',
        if (resolvedStopover.isNotEmpty) 'waypoints': resolvedStopover,
      };
      return Uri.https('www.google.com', '/maps/embed/v1/directions', params)
          .toString();
    }

    final effectiveDaddr = resolvedStopover.isNotEmpty
        ? '$resolvedStopover to:$resolvedDest'
        : resolvedDest;
    return Uri.https('maps.google.com', '/maps', <String, String>{
      'saddr': resolvedOrigin,
      'daddr': effectiveDaddr,
      'hl': isArabic ? 'ar' : 'en',
      't': satellite ? 'k' : 'm',
      'z': '$zoom',
      'output': 'embed',
    }).toString();
  }

  /// Builds a real interactive in-app Google Maps embed URL centered on a place
  /// or coordinate pair.
  static String buildEmbeddedPlaceUrl({
    required String query,
    double? lat,
    double? lng,
    bool isArabic = true,
    bool satellite = false,
    int zoom = 14,
  }) {
    final String resolvedTarget;
    if (lat != null && lng != null) {
      resolvedTarget = '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';
    } else {
      final trimmed = query.trim();
      final resolved = _resolveEmbeddedLocationParam(trimmed);
      resolvedTarget = resolved.isNotEmpty ? resolved : '24.71360,46.67530';
    }

    if (hasActiveApiKey) {
      return Uri.https('www.google.com', '/maps/embed/v1/place', <String, String>{
        'key': _activeApiKey,
        'q': resolvedTarget,
        'maptype': satellite ? 'satellite' : 'roadmap',
        'language': isArabic ? 'ar' : 'en',
        'zoom': '$zoom',
      }).toString();
    }

    return Uri.https('maps.google.com', '/maps', <String, String>{
      'q': resolvedTarget,
      'hl': isArabic ? 'ar' : 'en',
      't': satellite ? 'k' : 'm',
      'z': '$zoom',
      'output': 'embed',
    }).toString();
  }

  /// Official Cross-Platform Google Maps Directions URL builder.
  static String buildDirectionsUrl(
    String origin,
    String destination, {
    String? stopover,
  }) {
    final cleanOrigin = _qualifyPlaceQuery(origin);
    final cleanDest = _qualifyPlaceQuery(destination);
    final params = <String, String>{
      'api': '1',
      'origin': cleanOrigin,
      'destination': cleanDest,
      if (stopover != null && stopover.trim().isNotEmpty)
        'waypoints': _qualifyPlaceQuery(stopover),
      'travelmode': 'driving',
    };
    return Uri.https('www.google.com', '/maps/dir/', params).toString();
  }

  /// Official Cross-Platform Google Maps Place Search URL builder.
  static String buildPlaceSearchUrl(
    String query, {
    double? lat,
    double? lng,
  }) {
    final trimmed = query.trim();
    final String effectiveQuery;
    if (trimmed.isEmpty && lat != null && lng != null) {
      effectiveQuery =
          '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
    } else if (trimmed.isNotEmpty) {
      effectiveQuery = _qualifyPlaceQuery(trimmed);
    } else {
      effectiveQuery = 'Riyadh, Saudi Arabia';
    }
    return Uri.https('www.google.com', '/maps/search/', <String, String>{
      'api': '1',
      'query': effectiveQuery,
    }).toString();
  }

  static String _qualifyPlaceQuery(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return 'Riyadh, Saudi Arabia';
    final entry = resolveHubEntry(cleaned);
    if (entry != null && entry.zoneCode == 'gcc') {
      return cleaned;
    }
    final lower = cleaned.toLowerCase();
    if (lower.contains('saudi') ||
        lower.contains('السعودية') ||
        lower.contains('المملكة') ||
        lower.contains('ksa') ||
        lower.contains('qatar') ||
        lower.contains('قطر') ||
        lower.contains('uae') ||
        lower.contains('الإمارات') ||
        lower.contains('kuwait') ||
        lower.contains('الكويت') ||
        lower.contains('bahrain') ||
        lower.contains('البحرين') ||
        lower.contains('oman') ||
        lower.contains('عمان')) {
      return cleaned;
    }
    return '$cleaned, Saudi Arabia';
  }

  /// Expanded bilingual Saudi Arabia (major cities, industrial zones, airports,
  /// mega-projects, and logistics hubs) and GCC cross-border corridors catalog.
  static const List<MashwarGeoHubEntry> bilingualGeoCatalog = [
    // Riyadh & Central Region Hubs
    MashwarGeoHubEntry(
      id: 'riyadh',
      nameAr: 'الرياض',
      nameEn: 'Riyadh',
      govAr: 'منطقة الرياض',
      govEn: 'Riyadh Region',
      lat: 24.7136,
      lng: 46.6753,
      zoneCode: 'riyadh',
      aliases: ['وسط الرياض', 'العليا', 'الملز', 'olaya', 'malaz', 'central riyadh'],
    ),
    MashwarGeoHubEntry(
      id: 'kafd',
      nameAr: 'كافد',
      nameEn: 'KAFD',
      govAr: 'الرياض · المركز المالي',
      govEn: 'KAFD · Riyadh',
      lat: 24.7648,
      lng: 46.6406,
      zoneCode: 'riyadh',
      aliases: ['مركز الملك عبدالله المالي', 'king abdullah financial district', 'kafd riyadh'],
    ),
    MashwarGeoHubEntry(
      id: 'diriyah',
      nameAr: 'الدرعية',
      nameEn: 'Diriyah',
      govAr: 'منطقة الرياض',
      govEn: 'Diriyah · Riyadh',
      lat: 24.7340,
      lng: 46.5760,
      zoneCode: 'riyadh',
      aliases: ['بجيري', 'الدرعية التاريخية', 'bujairi', 'diriyah gate'],
    ),
    MashwarGeoHubEntry(
      id: 'riyadh_industrial_2',
      nameAr: 'الصناعية الثانية',
      nameEn: '2nd Industrial City',
      govAr: 'الرياض · المدينة الصناعية الثانية',
      govEn: '2nd Industrial City · Riyadh',
      lat: 24.5446,
      lng: 46.8732,
      zoneCode: 'industrial',
      aliases: ['المنطقة الصناعية', 'الصناعية', 'صناعية الرياض', 'طريق الخرج', 'industrial city', 'second industrial'],
    ),
    MashwarGeoHubEntry(
      id: 'ruh_airport',
      nameAr: 'مطار الملك خالد الدولي',
      nameEn: 'King Khalid Int\'l Airport (RUH)',
      govAr: 'منطقة الرياض',
      govEn: 'RUH Airport · Riyadh',
      lat: 24.9576,
      lng: 46.6988,
      zoneCode: 'airport',
      aliases: ['المطار', 'مطار الرياض', 'ruh', 'riyadh airport', 'kkia'],
    ),
    MashwarGeoHubEntry(
      id: 'qiddiya',
      nameAr: 'القدية',
      nameEn: 'Qiddiya',
      govAr: 'منطقة الرياض',
      govEn: 'Qiddiya · Riyadh',
      lat: 24.5880,
      lng: 46.3220,
      zoneCode: 'riyadh',
      aliases: ['مشروع القدية', 'qiddiya city'],
    ),
    MashwarGeoHubEntry(
      id: 'al_kharj',
      nameAr: 'الخرج',
      nameEn: 'Al Kharj',
      govAr: 'منطقة الرياض',
      govEn: 'Al Kharj · Riyadh Region',
      lat: 24.1556,
      lng: 47.3346,
      zoneCode: 'riyadh',
      aliases: ['محافظة الخرج', 'kharj'],
    ),

    // Western Region (Makkah, Jeddah, Taif)
    MashwarGeoHubEntry(
      id: 'jeddah',
      nameAr: 'جدة',
      nameEn: 'Jeddah',
      govAr: 'منطقة مكة المكرمة',
      govEn: 'Jeddah · Makkah Region',
      lat: 21.4858,
      lng: 39.1925,
      zoneCode: 'west_hijaz',
      aliases: ['جده', 'كورنيش جدة', 'أبحر', 'التحلية', 'jeddah corniche', 'obhur'],
    ),
    MashwarGeoHubEntry(
      id: 'jed_airport',
      nameAr: 'مطار الملك عبدالعزيز الدولي',
      nameEn: 'King Abdulaziz Int\'l Airport (JED)',
      govAr: 'جدة · منطقة مكة المكرمة',
      govEn: 'JED Airport · Jeddah',
      lat: 21.6796,
      lng: 39.1565,
      zoneCode: 'airport',
      aliases: ['مطار جدة', 'صالة 1', 'jed', 'jeddah airport', 'kaia'],
    ),
    MashwarGeoHubEntry(
      id: 'makkah',
      nameAr: 'مكة المكرمة',
      nameEn: 'Makkah',
      govAr: 'منطقة مكة المكرمة',
      govEn: 'Makkah Region',
      lat: 21.3891,
      lng: 39.8579,
      zoneCode: 'west_hijaz',
      aliases: ['مكة', 'مكه', 'الحرم', 'العزيزية', 'mecca', 'makkah al mukarramah'],
    ),
    MashwarGeoHubEntry(
      id: 'taif',
      nameAr: 'الطائف',
      nameEn: 'Taif',
      govAr: 'منطقة مكة المكرمة',
      govEn: 'Taif · Makkah Region',
      lat: 21.2703,
      lng: 40.4158,
      zoneCode: 'west_hijaz',
      aliases: ['الطايف', 'الهدا', 'الشفا', 'al hada', 'shafa'],
    ),

    // Madinah & Red Sea Coast
    MashwarGeoHubEntry(
      id: 'madinah',
      nameAr: 'المدينة المنورة',
      nameEn: 'Madinah',
      govAr: 'منطقة المدينة المنورة',
      govEn: 'Madinah Region',
      lat: 24.5247,
      lng: 39.5692,
      zoneCode: 'madinah',
      aliases: ['المدينة', 'طيبة', 'medina', 'al madinah'],
    ),
    MashwarGeoHubEntry(
      id: 'yanbu',
      nameAr: 'ينبع',
      nameEn: 'Yanbu',
      govAr: 'منطقة المدينة المنورة',
      govEn: 'Yanbu · Madinah Region',
      lat: 24.0232,
      lng: 38.1900,
      zoneCode: 'madinah',
      aliases: ['ينبع الصناعية', 'ميناء ينبع', 'yanbu industrial'],
    ),

    // Eastern Province Hubs
    MashwarGeoHubEntry(
      id: 'dammam',
      nameAr: 'الدمام',
      nameEn: 'Dammam',
      govAr: 'المنطقة الشرقية',
      govEn: 'Eastern Province',
      lat: 26.4207,
      lng: 50.0888,
      zoneCode: 'east',
      aliases: ['ميناء الملك عبدالعزيز', 'الشرقية', 'dammam port'],
    ),
    MashwarGeoHubEntry(
      id: 'khobar',
      nameAr: 'الخبر',
      nameEn: 'Al Khobar',
      govAr: 'المنطقة الشرقية',
      govEn: 'Al Khobar · Eastern Province',
      lat: 26.2172,
      lng: 50.1971,
      zoneCode: 'east',
      aliases: ['كورنيش الخبر', 'العقربية', 'khobar'],
    ),
    MashwarGeoHubEntry(
      id: 'dhahran',
      nameAr: 'الظهران',
      nameEn: 'Dhahran',
      govAr: 'المنطقة الشرقية',
      govEn: 'Dhahran · Eastern Province',
      lat: 26.2361,
      lng: 50.0393,
      zoneCode: 'east',
      aliases: ['أرامكو', 'إثراء', 'aramco', 'ithra'],
    ),
    MashwarGeoHubEntry(
      id: 'jubail',
      nameAr: 'الجبيل',
      nameEn: 'Jubail',
      govAr: 'المنطقة الشرقية',
      govEn: 'Jubail Industrial City · Eastern Province',
      lat: 27.0046,
      lng: 49.6583,
      zoneCode: 'east',
      aliases: ['الجبيل الصناعية', 'الهيئة الملكية بالجبيل', 'jubail industrial'],
    ),
    MashwarGeoHubEntry(
      id: 'al_ahsa',
      nameAr: 'الأحساء',
      nameEn: 'Al-Ahsa',
      govAr: 'المنطقة الشرقية',
      govEn: 'Al-Ahsa · Eastern Province',
      lat: 25.3800,
      lng: 49.5888,
      zoneCode: 'east',
      aliases: ['الاحساء', 'الهفوف', 'المبرز', 'hofuf', 'ahsa'],
    ),
    MashwarGeoHubEntry(
      id: 'dmm_airport',
      nameAr: 'مطار الملك فهد الدولي',
      nameEn: 'King Fahd Int\'l Airport (DMM)',
      govAr: 'المنطقة الشرقية',
      govEn: 'DMM Airport · Dammam',
      lat: 26.4712,
      lng: 49.7979,
      zoneCode: 'airport',
      aliases: ['مطار الدمام', 'dmm', 'kfia'],
    ),

    // Qassim, Northern & Southern Regions
    MashwarGeoHubEntry(
      id: 'qassim',
      nameAr: 'القصيم',
      nameEn: 'Qassim',
      govAr: 'منطقة القصيم',
      govEn: 'Qassim Region',
      lat: 26.3260,
      lng: 43.9750,
      zoneCode: 'qassim',
      aliases: ['بريدة', 'عنيزة', 'الرس', 'buraydah', 'unaizah'],
    ),
    MashwarGeoHubEntry(
      id: 'hail',
      nameAr: 'حائل',
      nameEn: 'Hail',
      govAr: 'منطقة حائل',
      govEn: 'Hail Region',
      lat: 27.5114,
      lng: 41.7208,
      zoneCode: 'qassim',
      aliases: ['حايل', 'hayel'],
    ),
    MashwarGeoHubEntry(
      id: 'abha',
      nameAr: 'أبها',
      nameEn: 'Abha',
      govAr: 'منطقة عسير',
      govEn: 'Abha · Asir Region',
      lat: 18.2164,
      lng: 42.5053,
      zoneCode: 'south',
      aliases: ['ابها', 'خميس مشيط', 'عسير', 'khamis mushait', 'asir'],
    ),
    MashwarGeoHubEntry(
      id: 'jazan',
      nameAr: 'جازان',
      nameEn: 'Jazan',
      govAr: 'منطقة جازان',
      govEn: 'Jazan Region',
      lat: 16.8892,
      lng: 42.5511,
      zoneCode: 'south',
      aliases: ['جيزان', 'jizan'],
    ),
    MashwarGeoHubEntry(
      id: 'tabuk',
      nameAr: 'تبوك',
      nameEn: 'Tabuk',
      govAr: 'منطقة تبوك',
      govEn: 'Tabuk Region',
      lat: 28.3838,
      lng: 36.5550,
      zoneCode: 'north',
      aliases: ['محافظة تبوك'],
    ),
    MashwarGeoHubEntry(
      id: 'neom',
      nameAr: 'نيوم',
      nameEn: 'NEOM',
      govAr: 'منطقة تبوك · نيوم',
      govEn: 'NEOM · Tabuk Region',
      lat: 28.0000,
      lng: 35.2000,
      zoneCode: 'north',
      aliases: ['ذا لاين', 'أوكساجون', 'تروجينا', 'the line', 'oxagon'],
    ),

    // GCC Cross-Border Corridors
    MashwarGeoHubEntry(
      id: 'manama',
      nameAr: 'المنامة',
      nameEn: 'Manama, Bahrain',
      govAr: 'مملكة البحرين',
      govEn: 'Kingdom of Bahrain',
      lat: 26.2285,
      lng: 50.5860,
      zoneCode: 'gcc',
      aliases: ['البحرين', 'جسر الملك فهد', 'bahrain', 'manama'],
    ),
    MashwarGeoHubEntry(
      id: 'dubai',
      nameAr: 'دبي',
      nameEn: 'Dubai, UAE',
      govAr: 'الإمارات العربية المتحدة',
      govEn: 'United Arab Emirates',
      lat: 25.2048,
      lng: 55.2708,
      zoneCode: 'gcc',
      aliases: ['أبوظبي', 'الامارات', 'abu dhabi', 'uae', 'dubai'],
    ),
    MashwarGeoHubEntry(
      id: 'kuwait',
      nameAr: 'الكويت',
      nameEn: 'Kuwait City, Kuwait',
      govAr: 'دولة الكويت',
      govEn: 'State of Kuwait',
      lat: 29.3759,
      lng: 47.9774,
      zoneCode: 'gcc',
      aliases: ['مدينة الكويت', 'kuwait'],
    ),
    MashwarGeoHubEntry(
      id: 'muscat',
      nameAr: 'مسقط',
      nameEn: 'Muscat, Oman',
      govAr: 'سلطنة عُمان',
      govEn: 'Sultanate of Oman',
      lat: 23.5880,
      lng: 58.3829,
      zoneCode: 'gcc',
      aliases: ['عمان', 'oman', 'muscat'],
    ),
  ];

  /// Backward-compatible Geo-Catalog map indexed by Arabic hub name.
  static final Map<String, Map<String, dynamic>> qatarCitiesCatalog = {
    for (final e in bilingualGeoCatalog)
      e.nameAr: {
        'lat': e.lat,
        'lng': e.lng,
        'gov': e.govAr,
        'nameEn': e.nameEn,
        'govEn': e.govEn,
        'zone': e.zoneCode,
      },
  };

  static String _normalizeSearchToken(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
  }

  static bool _containsArabic(String text) {
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  }

  /// Resolves a free-form Arabic or English location/address string to the best
  /// matching [MashwarGeoHubEntry] in the catalog.
  static MashwarGeoHubEntry? resolveHubEntry(String rawLocation) {
    final norm = _normalizeSearchToken(rawLocation);
    if (norm.isEmpty) return null;

    // 1. Exact Arabic or English name match
    for (final e in bilingualGeoCatalog) {
      if (_normalizeSearchToken(e.nameAr) == norm ||
          _normalizeSearchToken(e.nameEn) == norm) {
        return e;
      }
    }

    // 2. Specific hub / street / landmark substring match (check more specific entries before generic Riyadh/Jeddah/Dammam)
    final prioritized = [
      ...bilingualGeoCatalog.where((e) =>
          e.id != 'riyadh' && e.id != 'jeddah' && e.id != 'dammam' && e.id != 'makkah'),
      ...bilingualGeoCatalog.where((e) =>
          e.id == 'makkah' || e.id == 'dammam' || e.id == 'jeddah' || e.id == 'riyadh'),
    ];

    for (final e in prioritized) {
      final arNorm = _normalizeSearchToken(e.nameAr);
      final enNorm = _normalizeSearchToken(e.nameEn);
      if (norm.contains(arNorm) ||
          arNorm.contains(norm) ||
          norm.contains(enNorm) ||
          enNorm.split(' ').first.length >= 4 &&
              norm.contains(enNorm.split(' ').first)) {
        return e;
      }
      for (final alias in e.aliases) {
        final aliasNorm = _normalizeSearchToken(alias);
        if (aliasNorm.isNotEmpty && norm.contains(aliasNorm)) {
          return e;
        }
      }
    }
    return null;
  }

  /// Returns coordinates for a known hub/address if resolvable.
  static ({double lat, double lng})? resolveCoordinates(String rawLocation) {
    final entry = resolveHubEntry(rawLocation);
    if (entry == null) return null;
    return (lat: entry.lat, lng: entry.lng);
  }

  /// Search places on Web & Mobile:
  /// (a) When an API key is configured, calls CORS-friendly Google Places API (New)
  ///     (`POST https://places.googleapis.com/v1/places:autocomplete` with `X-Goog-Api-Key`),
  ///     falling back to legacy Places REST on native if needed.
  /// (b) Merges/falls back to the instant bilingual Qatar & GCC geo-catalog.
  Future<List<LocationSearchResult>> searchPlaces(String query) async {
    final rawTrimmed = query.trim();
    if (rawTrimmed.isEmpty) return [];

    await _ensureRuntimeKeyInitialized();
    final activeKey = apiKey;
    final isArQuery = _containsArabic(rawTrimmed);
    final localMatches = searchCatalogSync(rawTrimmed, preferArabic: isArQuery);

    if (activeKey.isNotEmpty) {
      // (a) Primary: Google Places API (New) — CORS-friendly POST v1 endpoint
      try {
        final v1Uri = Uri.parse(
          'https://places.googleapis.com/v1/places:autocomplete',
        );
        final response = await _client
            .post(
              v1Uri,
              headers: <String, String>{
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': activeKey,
                'X-Goog-FieldMask':
                    'suggestions.placePrediction.placeId,suggestions.placePrediction.text.text,suggestions.placePrediction.structuredFormat',
                'X-Goog-Maps-Solution-ID': _solutionAttributionId,
              },
              body: json.encode(<String, dynamic>{
                'input': rawTrimmed,
                'languageCode': isArQuery ? 'ar' : 'en',
                'regionCode': 'sa',
                'locationBias': <String, dynamic>{
                  'circle': <String, dynamic>{
                    'center': <String, double>{
                      'latitude': 24.7136,
                      'longitude': 46.6753,
                    },
                    'radius': 50000.0,
                  },
                },
              }),
            )
            .timeout(const Duration(seconds: 4));

        if (response.statusCode == 200) {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic> &&
              decoded['suggestions'] is List) {
            final suggestions = decoded['suggestions'] as List;
            final remoteResults = <LocationSearchResult>[];
            for (final item in suggestions) {
              if (item is! Map) continue;
              final pred = item['placePrediction'];
              if (pred is! Map) continue;
              final structured = pred['structuredFormat'] as Map?;
              final mainText =
                  (structured?['mainText']?['text'] ?? pred['text']?['text'] ?? '')
                      .toString()
                      .trim();
              if (mainText.isEmpty) continue;
              final secondaryText =
                  (structured?['secondaryText']?['text'] ??
                          (isArQuery ? 'السعودية' : 'Saudi Arabia'))
                      .toString()
                      .trim();
              final coords = resolveCoordinates(mainText) ??
                  resolveCoordinates('$mainText $secondaryText');
              remoteResults.add(
                LocationSearchResult(
                  placeId: (pred['placeId'] ?? '').toString(),
                  mainText: mainText,
                  secondaryText: secondaryText,
                  latitude: coords?.lat,
                  longitude: coords?.lng,
                  googleMapsPlaceUrl: buildPlaceSearchUrl(
                    '$mainText, $secondaryText',
                    lat: coords?.lat,
                    lng: coords?.lng,
                  ),
                ),
              );
            }
            if (remoteResults.isNotEmpty) {
              return _mergeUniqueResults(remoteResults, localMatches);
            }
          }
        }
      } catch (_) {
        // Proceed to native legacy fallback or local catalog
      }

      // Secondary fallback on Native ONLY (never call legacy REST on Web due to CORS)
      if (!kIsWeb) {
        try {
          final legacyUri = Uri.parse(
            'https://maps.googleapis.com/maps/api/place/autocomplete/json?'
            'input=${Uri.encodeComponent(rawTrimmed)}&'
            'components=country:sa&'
            'language=${isArQuery ? "ar" : "en"}&'
            'key=$activeKey',
          );
          final response = await _client
              .get(legacyUri)
              .timeout(const Duration(seconds: 4));
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            if (data is Map &&
                data['status'] == 'OK' &&
                data['predictions'] is List) {
              final predictions = data['predictions'] as List;
              final legacyResults = predictions.map((p) {
                final structured = p['structured_formatting'] ?? {};
                final mainText =
                    (structured['main_text'] ?? p['description'] ?? '')
                        .toString();
                final secondaryText =
                    (structured['secondary_text'] ?? (isArQuery ? 'السعودية' : 'Saudi Arabia'))
                        .toString();
                final coords = resolveCoordinates(mainText);
                return LocationSearchResult(
                  placeId: (p['place_id'] ?? '').toString(),
                  mainText: mainText,
                  secondaryText: secondaryText,
                  latitude: coords?.lat,
                  longitude: coords?.lng,
                  googleMapsPlaceUrl: buildPlaceSearchUrl(
                    '$mainText, $secondaryText',
                    lat: coords?.lat,
                    lng: coords?.lng,
                  ),
                );
              }).toList();
              if (legacyResults.isNotEmpty) {
                return _mergeUniqueResults(legacyResults, localMatches);
              }
            }
          }
        } catch (_) {}
      }
    }

    return localMatches;
  }

  /// Instant synchronous bilingual search against [bilingualGeoCatalog].
  static List<LocationSearchResult> searchCatalogSync(
    String query, {
    bool? preferArabic,
  }) {
    final norm = _normalizeSearchToken(query);
    if (norm.isEmpty) return const [];
    final isAr = preferArabic ?? _containsArabic(query);

    final matches = <LocationSearchResult>[];
    for (final entry in bilingualGeoCatalog) {
      final matched = _normalizeSearchToken(entry.nameAr).contains(norm) ||
          _normalizeSearchToken(entry.nameEn).contains(norm) ||
          _normalizeSearchToken(entry.govAr).contains(norm) ||
          _normalizeSearchToken(entry.govEn).contains(norm) ||
          entry.aliases.any((a) => _normalizeSearchToken(a).contains(norm));
      if (matched) {
        final primary = isAr ? entry.nameAr : entry.nameEn;
        final secondary = isAr
            ? '${entry.govAr} · ${entry.nameEn}'
            : '${entry.govEn} · ${entry.nameAr}';
        matches.add(
          LocationSearchResult(
            placeId: 'sa_${entry.id}',
            mainText: primary,
            secondaryText: secondary,
            latitude: entry.lat,
            longitude: entry.lng,
            googleMapsPlaceUrl: buildPlaceSearchUrl(
              entry.nameEn,
              lat: entry.lat,
              lng: entry.lng,
            ),
          ),
        );
      }
    }
    return matches;
  }

  static List<LocationSearchResult> _mergeUniqueResults(
    List<LocationSearchResult> primary,
    List<LocationSearchResult> secondary,
  ) {
    final out = <LocationSearchResult>[...primary];
    for (final candidate in secondary) {
      final candNorm = _normalizeSearchToken(candidate.mainText);
      final candHub = resolveHubEntry(candidate.mainText);
      final exists = out.any((existing) {
        if (_normalizeSearchToken(existing.mainText) == candNorm) return true;
        final exHub = resolveHubEntry(existing.mainText);
        return candHub != null && exHub != null && candHub.id == exHub.id;
      });
      if (!exists) {
        out.add(candidate);
      }
    }
    return out;
  }

  /// Calculates driving route, road-network distance, travel duration, polyline,
  /// and accurate dynamic highway corridor name between [origin] and [destination].
  Future<RouteDetails> getRouteDetails(
    String origin,
    String destination,
  ) async {
    await _ensureRuntimeKeyInitialized();
    final activeKey = apiKey;
    final heuristic = estimateRouteSync(origin, destination);

    if (activeKey.isNotEmpty) {
      // 1. Modern Google Routes API v2 (`computeRoutes`)
      try {
        final routesUri = Uri.parse(
          'https://routes.googleapis.com/directions/v2:computeRoutes',
        );
        final response = await _client
            .post(
              routesUri,
              headers: <String, String>{
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': activeKey,
                'X-Goog-FieldMask':
                    'routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline,routes.description',
                'X-Goog-Maps-Solution-ID': _solutionAttributionId,
              },
              body: json.encode(<String, dynamic>{
                'origin': heuristic.originLat != null &&
                        heuristic.originLng != null
                    ? <String, dynamic>{
                        'location': <String, dynamic>{
                          'latLng': <String, double>{
                            'latitude': heuristic.originLat!,
                            'longitude': heuristic.originLng!,
                          },
                        },
                      }
                    : <String, dynamic>{
                        'address': _qualifyPlaceQuery(origin),
                      },
                'destination': heuristic.destLat != null &&
                        heuristic.destLng != null
                    ? <String, dynamic>{
                        'location': <String, dynamic>{
                          'latLng': <String, double>{
                            'latitude': heuristic.destLat!,
                            'longitude': heuristic.destLng!,
                          },
                        },
                      }
                    : <String, dynamic>{
                        'address': _qualifyPlaceQuery(destination),
                      },
                'travelMode': 'DRIVE',
                'routingPreference': 'TRAFFIC_AWARE',
                'languageCode': 'ar',
                'units': 'METRIC',
              }),
            )
            .timeout(const Duration(seconds: 4));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data is Map &&
              data['routes'] is List &&
              (data['routes'] as List).isNotEmpty) {
            final route = (data['routes'] as List).first as Map;
            final distanceMeters =
                (route['distanceMeters'] as num?)?.toDouble() ??
                    (heuristic.distanceKm * 1000.0);
            final rawDuration = (route['duration'] ?? '').toString();
            final durationSeconds = int.tryParse(
                  rawDuration.replaceAll('s', '').split('.').first,
                ) ??
                (heuristic.durationMinutes * 60);
            final encodedPoly =
                (route['polyline']?['encodedPolyline'] ?? '').toString();
            final decodedPts = encodedPoly.isNotEmpty
                ? decodePolyline(encodedPoly)
                : heuristic.polylinePoints;
            final apiDesc = (route['description'] ?? '').toString().trim();

            return RouteDetails(
              distanceKm: math.max(1.0, (distanceMeters / 1000.0).roundToDouble()),
              durationMinutes: math.max(3, (durationSeconds / 60.0).round()),
              polyline: encodedPoly,
              startAddress: heuristic.startAddress,
              endAddress: heuristic.endAddress,
              originLat: decodedPts.isNotEmpty
                  ? decodedPts.first.lat
                  : heuristic.originLat,
              originLng: decodedPts.isNotEmpty
                  ? decodedPts.first.lng
                  : heuristic.originLng,
              destLat: decodedPts.isNotEmpty
                  ? decodedPts.last.lat
                  : heuristic.destLat,
              destLng: decodedPts.isNotEmpty
                  ? decodedPts.last.lng
                  : heuristic.destLng,
              corridorHighwayAr:
                  apiDesc.isNotEmpty ? apiDesc : heuristic.corridorHighwayAr,
              corridorHighwayEn: heuristic.corridorHighwayEn,
              googleMapsDirectionsUrl: heuristic.googleMapsDirectionsUrl,
              polylinePoints: decodedPts,
            );
          }
        }
      } catch (_) {}

      // 2. Native-only legacy Directions REST fallback (compatibility with MockClient tests)
      if (!kIsWeb) {
        try {
          final uri = Uri.parse(
            'https://maps.googleapis.com/maps/api/directions/json?'
            'origin=${Uri.encodeComponent(_qualifyPlaceQuery(origin))}&'
            'destination=${Uri.encodeComponent(_qualifyPlaceQuery(destination))}&'
            'region=sa&'
            'language=ar&'
            'key=$activeKey',
          );
          final response = await _client
              .get(uri)
              .timeout(const Duration(seconds: 4));
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            if (data is Map &&
                data['status'] == 'OK' &&
                data['routes'] is List &&
                (data['routes'] as List).isNotEmpty) {
              final route = (data['routes'] as List).first;
              final leg = (route['legs'] as List).first;
              final distanceMeters =
                  (leg['distance']['value'] as num).toDouble();
              final durationSeconds =
                  (leg['duration']['value'] as num).toInt();
              final encodedPoly =
                  (route['overview_polyline']?['points'] ?? '').toString();
              final summary = (route['summary'] ?? '').toString().trim();
              final decodedPts = encodedPoly.isNotEmpty
                  ? decodePolyline(encodedPoly)
                  : heuristic.polylinePoints;

              return RouteDetails(
                distanceKm:
                    math.max(1.0, (distanceMeters / 1000.0).roundToDouble()),
                durationMinutes: math.max(3, (durationSeconds / 60).round()),
                polyline: encodedPoly,
                startAddress:
                    (leg['start_address'] ?? heuristic.startAddress).toString(),
                endAddress:
                    (leg['end_address'] ?? heuristic.endAddress).toString(),
                originLat: heuristic.originLat,
                originLng: heuristic.originLng,
                destLat: heuristic.destLat,
                destLng: heuristic.destLng,
                corridorHighwayAr:
                    summary.isNotEmpty ? summary : heuristic.corridorHighwayAr,
                corridorHighwayEn: heuristic.corridorHighwayEn,
                googleMapsDirectionsUrl: heuristic.googleMapsDirectionsUrl,
                polylinePoints: decodedPts,
              );
            }
          }
        } catch (_) {}
      }
    }

    return heuristic;
  }

  /// Reverse geocodes coordinates to a readable Qatari/GCC address.
  Future<String> reverseGeocode(double latitude, double longitude) async {
    await _ensureRuntimeKeyInitialized();
    final activeKey = apiKey;

    if (activeKey.isNotEmpty && !kIsWeb) {
      try {
        final uri = Uri.parse(
          'https://maps.googleapis.com/maps/api/geocode/json?'
          'latlng=$latitude,$longitude&'
          'language=ar&'
          'key=$activeKey',
        );
        final response = await _client
            .get(uri)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data is Map &&
              data['status'] == 'OK' &&
              data['results'] is List &&
              (data['results'] as List).isNotEmpty) {
            return (data['results'][0]['formatted_address'] ?? 'المملكة العربية السعودية')
                .toString();
          }
        }
      } catch (_) {}
    }

    return _findNearestHubLabel(latitude, longitude);
  }

  /// Great-circle Haversine distance in kilometers between two WGS84 points.
  static double haversineDistanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  /// Synchronous, deterministic Haversine road-network route estimator with
  /// dynamic Qatar/GCC highway corridor classification.
  static RouteDetails estimateRouteSync(String origin, String destination) {
    final origEntry = resolveHubEntry(origin);
    final destEntry = resolveHubEntry(destination);

    final corridor = resolveCorridorHighway(
      origin: origin,
      destination: destination,
      origEntry: origEntry,
      destEntry: destEntry,
    );
    final directionsUrl = buildDirectionsUrl(origin, destination);

    if (origEntry != null && destEntry != null) {
      if (origEntry.id == destEntry.id) {
        // Intra-district / local neighborhood errand
        const localDist = 6.0;
        const localMins = 12;
        return RouteDetails(
          distanceKm: localDist,
          durationMinutes: localMins,
          polyline: '',
          startAddress: origEntry.govAr,
          endAddress: destEntry.govAr,
          originLat: origEntry.lat,
          originLng: origEntry.lng,
          destLat: destEntry.lat,
          destLng: destEntry.lng,
          corridorHighwayAr: corridor.ar,
          corridorHighwayEn: corridor.en,
          googleMapsDirectionsUrl: directionsUrl,
          polylinePoints: [
            (lat: origEntry.lat, lng: origEntry.lng),
            (lat: destEntry.lat + 0.008, lng: destEntry.lng + 0.006),
          ],
        );
      }

      final straightKm = haversineDistanceKm(
        origEntry.lat,
        origEntry.lng,
        destEntry.lat,
        destEntry.lng,
      );

      final double roadFactor;
      final double avgSpeedKmh;
      final int accessBufferMins;

      if (straightKm < 8.0) {
        roadFactor = 1.28;
        avgSpeedKmh = 50.0;
        accessBufferMins = 5;
      } else if (straightKm < 28.0) {
        roadFactor = 1.20;
        avgSpeedKmh = 74.0;
        accessBufferMins = 5;
      } else if (straightKm <= 130.0) {
        roadFactor = 1.17;
        avgSpeedKmh = 94.0;
        accessBufferMins = 6;
      } else {
        // GCC cross-border expressway
        roadFactor = 1.18;
        avgSpeedKmh = 104.0;
        accessBufferMins = 20;
      }

      final roadKm = math.max(4.0, (straightKm * roadFactor).roundToDouble());
      final travelMins =
          math.max(8, ((roadKm / avgSpeedKmh) * 60.0).round() + accessBufferMins);

      return RouteDetails(
        distanceKm: roadKm,
        durationMinutes: travelMins,
        polyline: '',
        startAddress: origEntry.govAr,
        endAddress: destEntry.govAr,
        originLat: origEntry.lat,
        originLng: origEntry.lng,
        destLat: destEntry.lat,
        destLng: destEntry.lng,
        corridorHighwayAr: corridor.ar,
        corridorHighwayEn: corridor.en,
        googleMapsDirectionsUrl: directionsUrl,
        polylinePoints: _buildCurvedPolylinePoints(
          origEntry.lat,
          origEntry.lng,
          destEntry.lat,
          destEntry.lng,
        ),
      );
    }

    // Fallback when one or both locations are custom free-text spots
    final known = origEntry ?? destEntry;
    return RouteDetails(
      distanceKm: 24.0,
      durationMinutes: 26,
      polyline: '',
      startAddress: origEntry?.govAr ?? (origin.trim().isEmpty ? 'الرياض' : origin.trim()),
      endAddress:
          destEntry?.govAr ?? (destination.trim().isEmpty ? 'جدة' : destination.trim()),
      originLat: origEntry?.lat ?? known?.lat ?? 24.7136,
      originLng: origEntry?.lng ?? known?.lng ?? 46.6753,
      destLat: destEntry?.lat ?? 21.4858,
      destLng: destEntry?.lng ?? 39.1925,
      corridorHighwayAr: corridor.ar,
      corridorHighwayEn: corridor.en,
      googleMapsDirectionsUrl: directionsUrl,
      polylinePoints: _buildCurvedPolylinePoints(
        origEntry?.lat ?? 24.7136,
        origEntry?.lng ?? 46.6753,
        destEntry?.lat ?? 21.4858,
        destEntry?.lng ?? 39.1925,
      ),
    );
  }

  /// Dynamically selects the real Saudi expressway/corridor connecting [origin] and [destination].
  static ({String ar, String en}) resolveCorridorHighway({
    required String origin,
    required String destination,
    MashwarGeoHubEntry? origEntry,
    MashwarGeoHubEntry? destEntry,
  }) {
    final a = origEntry ?? resolveHubEntry(origin);
    final b = destEntry ?? resolveHubEntry(destination);
    final zones = <String>{if (a != null) a.zoneCode, if (b != null) b.zoneCode};
    final ids = <String>{if (a != null) a.id, if (b != null) b.id};

    // 1. GCC Cross-border Expressways
    if (zones.contains('gcc')) {
      return (
        ar: 'طريق الخليج الدولي (جسر الملك فهد / منفذ البطحاء)',
        en: 'GCC International Highway (King Fahd Causeway / Al Batha)',
      );
    }

    // 2. Riyadh <-> Eastern Province (Dammam / Al Khobar / Jubail / Al-Ahsa)
    if (zones.contains('east') && (zones.contains('riyadh') || zones.contains('industrial') || zones.contains('qassim'))) {
      return (
        ar: 'طريق الرياض - الدمام السريع (طريق 40)',
        en: 'Riyadh–Dammam Expressway (Route 40)',
      );
    }

    // 3. Eastern Province Coastal Corridor
    if (zones.contains('east')) {
      if (ids.contains('jubail')) {
        return (
          ar: 'طريق الظهران - الجبيل السريع',
          en: 'Dhahran–Jubail Expressway',
        );
      }
      return (
        ar: 'طريق الملك فهد · محور الدمام والخبر',
        en: 'King Fahd Rd · Dammam–Al Khobar Corridor',
      );
    }

    // 4. Makkah / Jeddah <-> Madinah (Al Hijrah)
    if (zones.contains('madinah') && zones.contains('west_hijaz')) {
      return (
        ar: 'طريق الهجرة السريع (مكة - المدينة المنورة)',
        en: 'Al Hijrah Highway (Makkah–Madinah)',
      );
    }

    // 5. Riyadh <-> Jeddah / Makkah / Taif
    if (zones.contains('west_hijaz') && (zones.contains('riyadh') || zones.contains('industrial'))) {
      return (
        ar: 'طريق الرياض - الطائف - مكة السريع (طريق 40)',
        en: 'Riyadh–Taif–Makkah Expressway (Route 40)',
      );
    }

    // 6. Western Hijaz (Jeddah <-> Makkah / Taif)
    if (zones.contains('west_hijaz')) {
      return (
        ar: 'طريق مكة - جدة السريع (طريق الحرمين)',
        en: 'Makkah–Jeddah Expressway (Al Haramain Hwy)',
      );
    }

    // 7. Riyadh <-> Qassim / Hail
    if (zones.contains('qassim')) {
      return (
        ar: 'طريق الرياض - القصيم السريع (طريق 65)',
        en: 'Riyadh–Qassim Expressway (Route 65)',
      );
    }

    // 8. Northern Corridor (Tabuk / NEOM)
    if (zones.contains('north')) {
      return (
        ar: 'طريق تبوك - نيوم السريع (طريق 15)',
        en: 'Tabuk–NEOM Highway (Route 15)',
      );
    }

    // 9. Southern Corridor (Abha / Khamis Mushait / Jazan)
    if (zones.contains('south')) {
      return (
        ar: 'طريق الجنوب السريع · محور عسير (طريق 15)',
        en: 'Southern Region Expressway · Asir (Route 15)',
      );
    }

    // 10. Airport Corridor
    if (zones.contains('airport')) {
      return (
        ar: 'طريق المطار السريع (محور الملك سلمان)',
        en: 'Airport Expressway (King Salman Corridor)',
      );
    }

    // 11. Riyadh 2nd Industrial City Corridor
    if (zones.contains('industrial')) {
      return (
        ar: 'طريق الخرج السريع · محور الصناعية الثانية',
        en: 'Al Kharj Hwy · 2nd Industrial City Corridor',
      );
    }

    // 12. Central Riyadh Urban Arterial
    return (
      ar: 'طريق الملك فهد / الطريق الدائري الشمالي',
      en: 'King Fahd Rd / Northern Ring Road',
    );
  }

  static List<({double lat, double lng})> _buildCurvedPolylinePoints(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const int segments = 6;
    final dLat = lat2 - lat1;
    final dLng = lng2 - lng1;
    final pts = <({double lat, double lng})>[];
    for (int i = 0; i <= segments; i++) {
      final t = i / segments;
      final arch = math.sin(t * math.pi) * 0.06;
      pts.add((
        lat: lat1 + dLat * t + (-dLng * arch),
        lng: lng1 + dLng * t + (dLat * arch),
      ));
    }
    return pts;
  }

  /// Decodes a Google Maps encoded polyline string into WGS84 coordinate pairs.
  static List<({double lat, double lng})> decodePolyline(String encoded) {
    if (encoded.isEmpty) return const [];
    final points = <({double lat, double lng})>[];
    int index = 0;
    final len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        if (index >= len) return points;
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        if (index >= len) return points;
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add((lat: lat / 1e5, lng: lng / 1e5));
    }
    return points;
  }

  static String _findNearestHubLabel(double lat, double lng) {
    MashwarGeoHubEntry best = bilingualGeoCatalog.first;
    double bestDist = double.infinity;

    for (final entry in bilingualGeoCatalog) {
      final dist = haversineDistanceKm(lat, lng, entry.lat, entry.lng);
      if (dist < bestDist) {
        bestDist = dist;
        best = entry;
      }
    }
    return '${best.nameAr} (${best.govAr})';
  }
}
