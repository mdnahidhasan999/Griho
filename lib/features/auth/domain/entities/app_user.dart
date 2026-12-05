// noinspection SpellCheckingInspection
class AppUser {
  final String uid;
  final String publicId;
  final String name;
  final String? phoneNumber;
  final String? email;
  final String? photoUrl;
  final String? nidNumber;
  final DateTime? dateOfBirth;
  final String? occupation;
  final String? gender;
  final String? maritalStatus;
  final String? nidFrontUrl;
  final String? nidBackUrl;

  // The dashboard selected to open by default.
  final String? defaultDashboard;

  // Roles that have been authorized for this user.
  final List<String> availableRoles;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppUser({
    required this.uid,
    required this.publicId,
    required this.name,
    this.phoneNumber,
    this.email,
    this.photoUrl,
    this.nidNumber,
    this.dateOfBirth,
    this.occupation,
    this.gender,
    this.maritalStatus,
    this.nidFrontUrl,
    this.nidBackUrl,
    this.defaultDashboard,
    this.availableRoles = const [],
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasPhoneNumber =>
      phoneNumber != null && phoneNumber!.trim().isNotEmpty;

  bool get hasMultipleRoles => availableRoles.length > 1;

  bool hasRole(String role) {
    final normalized = role.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return availableRoles.any((r) => r.trim().toLowerCase() == normalized);
  }

  AppUser copyWith({
    String? uid,
    String? publicId,
    String? name,
    String? phoneNumber,
    String? email,
    String? photoUrl,
    String? nidNumber,
    DateTime? dateOfBirth,
    String? occupation,
    String? gender,
    String? maritalStatus,
    String? nidFrontUrl,
    String? nidBackUrl,
    String? defaultDashboard,
    List<String>? availableRoles,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      publicId: publicId ?? this.publicId,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      nidNumber: nidNumber ?? this.nidNumber,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      occupation: occupation ?? this.occupation,
      gender: gender ?? this.gender,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      nidFrontUrl: nidFrontUrl ?? this.nidFrontUrl,
      nidBackUrl: nidBackUrl ?? this.nidBackUrl,
      defaultDashboard: defaultDashboard ?? this.defaultDashboard,
      availableRoles: availableRoles != null
          ? List.unmodifiable(availableRoles)
          : this.availableRoles,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUser &&
        other.uid == uid &&
        other.publicId == publicId &&
        other.name == name &&
        other.phoneNumber == phoneNumber &&
        other.email == email &&
        other.photoUrl == photoUrl &&
        other.nidNumber == nidNumber &&
        other.dateOfBirth == dateOfBirth &&
        other.occupation == occupation &&
        other.gender == gender &&
        other.maritalStatus == maritalStatus &&
        other.nidFrontUrl == nidFrontUrl &&
        other.nidBackUrl == nidBackUrl &&
        other.defaultDashboard == defaultDashboard &&
        _listEquals(other.availableRoles, availableRoles) &&
        other.isActive == isActive &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    uid,
    publicId,
    name,
    phoneNumber,
    email,
    photoUrl,
    nidNumber,
    dateOfBirth,
    occupation,
    gender,
    maritalStatus,
    nidFrontUrl,
    nidBackUrl,
    defaultDashboard,
    Object.hashAll(availableRoles),
    isActive,
    createdAt,
    updatedAt,
  );

  @override
  String toString() {
    return 'AppUser(uid: $uid, publicId: $publicId, name: $name, '
        'defaultDashboard: $defaultDashboard, roles: $availableRoles, '
        'isActive: $isActive)';
  }
}
