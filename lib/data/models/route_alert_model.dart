class RouteAlertModel {
  final String id;
  final String fromCity;
  final String toCity;
  final String dateRange;
  final String category; // 'ركاب' or 'طرد'
  final bool isActive;
  final bool isExpired;

  /// Optional explicit expiry (end of the alert's date window). `null` means
  /// falls back to explicit calendar date or `createdAt + 7d` on persisted docs.
  final DateTime? expiresAt;

  /// Server-side creation time (read-only; never emitted by [toJson]).
  final DateTime? createdAt;

  const RouteAlertModel({
    required this.id,
    required this.fromCity,
    required this.toCity,
    required this.dateRange,
    required this.category,
    this.isActive = true,
    this.isExpired = false,
    this.expiresAt,
    this.createdAt,
  });

  static DateTime? _parseExplicitCalendarEndOfDay(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    int? year;
    int? month;
    int? day;
    final ymd = RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(cleaned);
    if (ymd != null) {
      year = int.tryParse(ymd.group(1)!);
      month = int.tryParse(ymd.group(2)!);
      day = int.tryParse(ymd.group(3)!);
    } else {
      final dmy =
          RegExp(r'(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(cleaned);
      if (dmy != null) {
        day = int.tryParse(dmy.group(1)!);
        month = int.tryParse(dmy.group(2)!);
        year = int.tryParse(dmy.group(3)!);
      }
    }
    if (year == null ||
        month == null ||
        day == null ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      return null;
    }
    return DateTime(year, month, day, 23, 59, 59);
  }

  /// Expired by legacy flag, explicit [expiresAt], explicit calendar date in
  /// [dateRange], or 7-day fallback TTL from [createdAt] on persisted docs.
  bool isExpiredAt([DateTime? now]) {
    if (isExpired) return true;
    final ref = now ?? DateTime.now();
    if (expiresAt != null) {
      return expiresAt!.isBefore(ref);
    }
    final explicit = _parseExplicitCalendarEndOfDay(dateRange);
    if (explicit != null) {
      return explicit.isBefore(ref);
    }
    if (createdAt != null && createdAt!.millisecondsSinceEpoch > 0) {
      return createdAt!.add(const Duration(days: 7)).isBefore(ref);
    }
    return false;
  }

  RouteAlertModel copyWith({
    String? id,
    String? fromCity,
    String? toCity,
    String? dateRange,
    String? category,
    bool? isActive,
    bool? isExpired,
    DateTime? expiresAt,
    DateTime? createdAt,
  }) {
    return RouteAlertModel(
      id: id ?? this.id,
      fromCity: fromCity ?? this.fromCity,
      toCity: toCity ?? this.toCity,
      dateRange: dateRange ?? this.dateRange,
      category: category ?? this.category,
      isActive: isActive ?? this.isActive,
      isExpired: isExpired ?? this.isExpired,
      expiresAt: expiresAt ?? this.expiresAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fromCity': fromCity,
      'toCity': toCity,
      'dateRange': dateRange,
      'category': category,
      'isActive': isActive,
      'isExpired': isExpired,
      if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
    };
  }

  static DateTime? _parseNullableDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    try {
      final dynamic converted = (raw as dynamic).toDate();
      if (converted is DateTime) return converted.toUtc();
    } catch (_) {}
    return null;
  }

  factory RouteAlertModel.fromJson(Map<String, dynamic> json) {
    return RouteAlertModel(
      id: (json['id'] ?? '').toString(),
      fromCity: (json['fromCity'] ?? '').toString(),
      toCity: (json['toCity'] ?? '').toString(),
      dateRange: (json['dateRange'] ?? '').toString(),
      category: (json['category'] ?? 'ركاب').toString(),
      isActive: json['isActive'] as bool? ?? true,
      isExpired: json['isExpired'] as bool? ?? false,
      expiresAt: _parseNullableDateTime(json['expiresAt']),
      createdAt: _parseNullableDateTime(json['createdAt']),
    );
  }
}
