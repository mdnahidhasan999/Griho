// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/app_user.dart';

class AppUserModel extends AppUser {
  const AppUserModel({
    required super.uid,
    required super.publicId,
    required super.name,
    super.phoneNumber,
    super.email,
    super.photoUrl,
    super.nidNumber,
    super.dateOfBirth,
    super.occupation,
    super.gender,
    super.maritalStatus,
    super.nidFrontUrl,
    super.nidBackUrl,
    super.defaultDashboard,
    super.availableRoles = const [],
    required super.isActive,
    required super.createdAt,
    required super.updatedAt,
  });

  static DateTime? _parseOptionalDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  static String? _parseOptionalString(dynamic raw) {
    if (raw == null) return null;
    final text = raw is String ? raw.trim() : raw.toString().trim();
    return text.isEmpty ? null : text;
  }

  static List<String> _parseRoles(dynamic rawRoles) {
    if (rawRoles is! List) return const <String>[];
    return List.unmodifiable(
      rawRoles
          .whereType<String>()
          .map((role) => role.trim().toLowerCase())
          .where((role) => role.isNotEmpty)
          .toSet()
          .toList(),
    );
  }

  factory AppUserModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final createdAt = _parseOptionalDate(json['createdAt']) ?? now;
    final updatedAt = _parseOptionalDate(json['updatedAt']) ?? createdAt;

    return AppUserModel(
      uid: _parseOptionalString(json['uid']) ?? '',
      publicId: _parseOptionalString(json['publicId'])?.toUpperCase() ?? '',
      name: _parseOptionalString(json['name']) ?? 'Unknown',
      phoneNumber: _parseOptionalString(json['phoneNumber']),
      email: _parseOptionalString(json['email'])?.toLowerCase(),
      photoUrl: _parseOptionalString(json['photoUrl']),
      nidNumber: _parseOptionalString(json['nidNumber']),
      dateOfBirth: _parseOptionalDate(json['dateOfBirth']),
      occupation: _parseOptionalString(json['occupation']),
      gender: _parseOptionalString(json['gender']),
      maritalStatus: _parseOptionalString(json['maritalStatus']),
      nidFrontUrl: _parseOptionalString(json['nidFrontUrl']),
      nidBackUrl: _parseOptionalString(json['nidBackUrl']),
      defaultDashboard: _parseOptionalString(
        json['defaultDashboard'],
      )?.toLowerCase(),
      availableRoles: _parseRoles(json['availableRoles']),
      isActive: json['isActive'] is bool ? json['isActive'] as bool : true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory AppUserModel.fromEntity(AppUser user) {
    return AppUserModel(
      uid: user.uid.trim(),
      publicId: user.publicId.trim().toUpperCase(),
      name: user.name.trim(),
      phoneNumber: _parseOptionalString(user.phoneNumber),
      email: _parseOptionalString(user.email)?.toLowerCase(),
      photoUrl: _parseOptionalString(user.photoUrl),
      nidNumber: _parseOptionalString(user.nidNumber),
      dateOfBirth: user.dateOfBirth,
      occupation: _parseOptionalString(user.occupation),
      gender: _parseOptionalString(user.gender),
      maritalStatus: _parseOptionalString(user.maritalStatus),
      nidFrontUrl: _parseOptionalString(user.nidFrontUrl),
      nidBackUrl: _parseOptionalString(user.nidBackUrl),
      defaultDashboard: _parseOptionalString(
        user.defaultDashboard,
      )?.toLowerCase(),
      availableRoles: _parseRoles(user.availableRoles),
      isActive: user.isActive,
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
    );
  }

  factory AppUserModel.fromFirestore(DocumentSnapshot doc) {
    final rawData = doc.data();
    final data = rawData is Map<String, dynamic>
        ? rawData
        : const <String, dynamic>{};

    return AppUserModel.fromJson({...data, 'uid': doc.id});
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'publicId': publicId,
      'name': name,
      'phoneNumber': phoneNumber,
      'email': email,
      'photoUrl': photoUrl,
      'nidNumber': nidNumber,
      'dateOfBirth': dateOfBirth != null
          ? Timestamp.fromDate(dateOfBirth!)
          : null,
      'occupation': occupation,
      'gender': gender,
      'maritalStatus': maritalStatus,
      'nidFrontUrl': nidFrontUrl,
      'nidBackUrl': nidBackUrl,
      'defaultDashboard': defaultDashboard,
      'availableRoles': availableRoles,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Map<String, dynamic> toFirestore() {
    return toJson();
  }
}
