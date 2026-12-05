class TenantSearchResult {
  /// Firebase Auth UID.
  /// Internal use only — never show this in UI.
  final String userId;

  /// Human-readable Griho ID.
  final String publicId;

  /// Registered Griho user's name.
  final String name;

  /// Registered Griho user's phone number.
  final String phone;

  /// Registered Griho user's email, if available.
  final String? email;

  /// Existing Tenant document ID, if this user is already a tenant.
  /// Internal use only — never show this in UI.
  final String? tenantId;

  /// Whether a Tenant document already exists for this Griho user.
  final bool isExistingTenant;

  const TenantSearchResult({
    required this.userId,
    required this.publicId,
    required this.name,
    required this.phone,
    this.email,
    this.tenantId,
    required this.isExistingTenant,
  });

  TenantSearchResult copyWith({
    String? userId,
    String? publicId,
    String? name,
    String? phone,
    Object? email = _unset,
    Object? tenantId = _unset,
    bool? isExistingTenant,
  }) {
    return TenantSearchResult(
      userId: userId ?? this.userId,
      publicId: publicId ?? this.publicId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: identical(email, _unset)
          ? this.email
          : (email is String ? email : null),
      tenantId: identical(tenantId, _unset)
          ? this.tenantId
          : (tenantId is String ? tenantId : null),
      isExistingTenant: isExistingTenant ?? this.isExistingTenant,
    );
  }

  static const Object _unset = Object();
}
