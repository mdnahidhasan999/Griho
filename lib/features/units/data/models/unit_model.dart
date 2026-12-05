// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/unit.dart';

class UnitModel extends Unit {
  const UnitModel({
    required super.id,
    required super.propertyId,
    required super.floorNumber,
    required super.unitNumber,
    super.name,
    required super.status,
    super.tenantUserId,
    required super.createdAt,
    required super.updatedAt,
  });

  factory UnitModel.fromEntity(Unit unit) {
    final trimmedName = unit.name?.trim();
    final trimmedTenantId = unit.tenantUserId?.trim();

    return UnitModel(
      id: unit.id.trim(),
      propertyId: unit.propertyId.trim(),
      floorNumber: unit.floorNumber,
      unitNumber: unit.unitNumber.trim(),
      name: (trimmedName == null || trimmedName.isEmpty) ? null : trimmedName,
      status: unit.status,
      tenantUserId: (trimmedTenantId == null || trimmedTenantId.isEmpty)
          ? null
          : trimmedTenantId,
      createdAt: unit.createdAt,
      updatedAt: unit.updatedAt,
    );
  }

  factory UnitModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Unit document ${document.id} contains no data.');
    }

    return UnitModel(
      id: document.id.trim(),
      propertyId: _readRequiredString(data, 'propertyId'),
      floorNumber: _readRequiredInt(data, 'floorNumber'),
      unitNumber: _readRequiredString(data, 'unitNumber'),
      name: _readOptionalString(data, 'name'),
      status: _unitStatusFromString(_readRequiredString(data, 'status')),
      tenantUserId: _readOptionalString(data, 'tenantUserId'),
      createdAt: _readDateTime(data, 'createdAt'),
      updatedAt: _readDateTime(data, 'updatedAt'),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'propertyId': propertyId,
      'floorNumber': floorNumber,
      'unitNumber': unitNumber,
      'name': name,
      'status': status.name,
      'tenantUserId': tenantUserId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  static String _readRequiredString(Map<String, dynamic> data, String field) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Unit field "$field" is missing or invalid.');
    }

    return value.trim();
  }

  static String? _readOptionalString(Map<String, dynamic> data, String field) {
    final value = data[field];

    if (value == null) {
      return null;
    }

    if (value is! String) {
      throw StateError('Unit field "$field" is invalid.');
    }

    final trimmed = value.trim();

    return trimmed.isEmpty ? null : trimmed;
  }

  static int _readRequiredInt(Map<String, dynamic> data, String field) {
    final value = data[field];

    if (value is int) {
      return value;
    }

    if (value is num && value.isFinite) {
      return value.toInt();
    }

    throw StateError('Unit field "$field" is missing or invalid.');
  }

  static DateTime _readDateTime(Map<String, dynamic> data, String field) {
    final value = data[field];

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      final parsed = DateTime.tryParse(value.trim());
      if (parsed != null) {
        return parsed;
      }
    }

    throw StateError('Unit field "$field" is missing or invalid.');
  }

  static UnitStatus _unitStatusFromString(String value) {
    final normalized = value.trim();
    return UnitStatus.values.firstWhere(
      (status) => status.name == normalized,
      orElse: () {
        throw StateError('Unknown unit status: $normalized');
      },
    );
  }
}
