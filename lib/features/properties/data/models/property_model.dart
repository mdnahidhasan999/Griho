// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/property.dart';

typedef PropertyModelJson = Map<String, dynamic>;
typedef PropertyModelDoc = DocumentSnapshot<PropertyModelJson>;

class PropertyModel extends Property {
  const PropertyModel({
    required super.id,
    required super.propertyCode,
    required super.ownerId,
    required super.name,
    super.address,
    super.description,
    required super.type,
    required super.status,
    required super.numberOfFloors,
    super.tenantUserIds = const [],
    required super.createdAt,
    required super.updatedAt,
  });

  factory PropertyModel.fromEntity(Property property) {
    return PropertyModel(
      id: property.id,
      propertyCode: property.propertyCode,
      ownerId: property.ownerId,
      name: property.name,
      address: property.address,
      description: property.description,
      type: property.type,
      status: property.status,
      numberOfFloors: property.numberOfFloors,
      tenantUserIds: property.tenantUserIds,
      createdAt: property.createdAt,
      updatedAt: property.updatedAt,
    );
  }

  factory PropertyModel.fromFirestore(PropertyModelDoc document) {
    final data = document.data();

    if (data == null) {
      throw StateError('Property document ${document.id} contains no data.');
    }

    final createdAt = _readDateTime(
      data,
      'createdAt',
      fallback: DateTime.now(),
    );
    final updatedAt = _readDateTime(data, 'updatedAt', fallback: createdAt);

    return PropertyModel(
      id: document.id,
      propertyCode: _readPropertyCode(data, document.id),
      ownerId: _readRequiredString(data, 'ownerId'),
      name: _readRequiredString(data, 'name'),
      address: _readOptionalString(data, 'address'),
      description: _readOptionalString(data, 'description'),
      type: _propertyTypeFromString(_readRequiredString(data, 'type')),
      status: _propertyStatusFromString(_readRequiredString(data, 'status')),
      numberOfFloors: _readNumberOfFloors(data),
      tenantUserIds: _readTenantUserIds(data),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  PropertyModelJson toFirestore() {
    final normalizedAddress = address?.trim();
    final normalizedDescription = description?.trim();
    final normalizedTenantIds = tenantUserIds
        .map((uid) => uid.trim())
        .where((uid) => uid.isNotEmpty)
        .toSet()
        .toList(growable: false);

    return {
      'propertyCode': propertyCode.trim(),
      'ownerId': ownerId.trim(),
      'name': name.trim(),
      'address': (normalizedAddress == null || normalizedAddress.isEmpty)
          ? null
          : normalizedAddress,
      'description':
          (normalizedDescription == null || normalizedDescription.isEmpty)
          ? null
          : normalizedDescription,
      'type': type.name,
      'status': status.name,
      'numberOfFloors': numberOfFloors,
      'tenantUserIds': normalizedTenantIds,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // ============================================================
  // PROPERTY CODE
  // ============================================================

  static String _readPropertyCode(PropertyModelJson data, String documentId) {
    final value = data['propertyCode'];

    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return 'PROP-${_legacyCodeFromDocumentId(documentId)}';
  }

  static String _legacyCodeFromDocumentId(String documentId) {
    final cleaned = documentId
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toUpperCase();

    if (cleaned.length <= 8) {
      return cleaned.padLeft(8, '0');
    }

    return cleaned.substring(0, 8);
  }

  // ============================================================
  // STRING READERS
  // ============================================================

  static String _readRequiredString(PropertyModelJson data, String field) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Property field "$field" is missing or invalid.');
    }

    return value.trim();
  }

  static String? _readOptionalString(PropertyModelJson data, String field) {
    final value = data[field];

    if (value == null) {
      return null;
    }

    if (value is! String) {
      throw StateError('Property field "$field" is invalid.');
    }

    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  // ============================================================
  // TENANT USER IDS
  // ============================================================

  static List<String> _readTenantUserIds(PropertyModelJson data) {
    final value = data['tenantUserIds'];

    if (value == null) {
      return const <String>[];
    }

    if (value is! List) {
      throw StateError('Property field "tenantUserIds" is invalid.');
    }

    return value
        .whereType<String>()
        .map((userId) => userId.trim())
        .where((userId) => userId.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  // ============================================================
  // NUMBER OF FLOORS
  // ============================================================

  static int _readNumberOfFloors(PropertyModelJson data) {
    final value = data['numberOfFloors'];

    if (value == null) {
      return 1;
    }

    int? floors;
    if (value is num) {
      floors = value.toInt();
    } else if (value is String) {
      floors = int.tryParse(value.trim());
    }

    if (floors == null) {
      throw StateError('Property field "numberOfFloors" is invalid.');
    }

    if (floors < 1) {
      throw StateError('Property field "numberOfFloors" must be at least 1.');
    }

    return floors;
  }

  // ============================================================
  // DATE
  // ============================================================

  static DateTime _readDateTime(
    PropertyModelJson data,
    String field, {
    DateTime? fallback,
  }) {
    final value = data[field];

    if (value == null) {
      if (fallback != null) {
        return fallback;
      }
      throw StateError('Property field "$field" is missing.');
    }

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is String) {
      final parsed = DateTime.tryParse(value.trim());
      if (parsed != null) {
        return parsed;
      }
    }

    throw StateError('Property field "$field" is invalid.');
  }

  // ============================================================
  // PROPERTY TYPE
  // ============================================================

  static PropertyType _propertyTypeFromString(String value) {
    final normalized = value.trim().toLowerCase();

    return PropertyType.values.firstWhere(
      (type) => type.name.toLowerCase() == normalized,
      orElse: () {
        throw StateError('Unknown property type: $value');
      },
    );
  }

  // ============================================================
  // PROPERTY STATUS
  // ============================================================

  static PropertyStatus _propertyStatusFromString(String value) {
    final normalized = value.trim().toLowerCase();

    return PropertyStatus.values.firstWhere(
      (status) => status.name.toLowerCase() == normalized,
      orElse: () {
        throw StateError('Unknown property status: $value');
      },
    );
  }
}
