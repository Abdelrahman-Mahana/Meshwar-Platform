class RouteAlertModel {
  final String id;
  final String fromCity;
  final String toCity;
  final String dateRange;
  final String category; // 'ركاب' or 'طرد'
  final bool isActive;
  final bool isExpired;

  /// Optional explicit expiry (end of the alert's date window). `null` means
  /// the alert never auto-expires (relative/free-text date ranges).
  final DateTime? expiresAt;

  const RouteAlertModel({
    required this.id,
    required this.fromCity,
    required this.toCity,
    required this.dateRange,
    required this.category,
    this.isActive = true,
    this.isExpired = false,
    this.expiresAt,
  });

  /// Expired either by the legacy flag or by an explicit past [expiresAt].
  bool isExpiredAt([DateTime? now]) =>
      isExpired ||
      (expiresAt != null && expiresAt!.isBefore(now ?? DateTime.now()));

  RouteAlertModel copyWith({
    String? id,
    String? fromCity,
    String? toCity,
    String? dateRange,
    String? category,
    bool? isActive,
    bool? isExpired,
    DateTime? expiresAt,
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
    );
  }
}
