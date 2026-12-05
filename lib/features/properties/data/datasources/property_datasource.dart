// noinspection SpellCheckingInspection
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/property.dart';
import '../models/property_model.dart';

typedef PropertyJsonMap = Map<String, dynamic>;

class PropertyDataSource {
  final FirebaseFirestore _firestore;

  PropertyDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String _collectionName = 'properties';

  CollectionReference<PropertyJsonMap> get _properties =>
      _firestore.collection(_collectionName);

  // ============================================================
  // GET PROPERTY BY FIRESTORE ID
  // ============================================================

  Future<PropertyModel?> getPropertyById(String propertyId) async {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      return null;
    }

    final document = await _properties.doc(normalizedPropertyId).get();

    if (!document.exists) {
      return null;
    }

    return PropertyModel.fromFirestore(document);
  }

  // ============================================================
  // GET PROPERTIES BY OWNER
  // ============================================================

  Future<List<PropertyModel>> getPropertiesByOwnerId(String ownerId) async {
    final normalizedOwnerId = ownerId.trim();

    if (normalizedOwnerId.isEmpty) {
      return const <PropertyModel>[];
    }

    try {
      final snapshot = await _properties
          .where('ownerId', isEqualTo: normalizedOwnerId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map(PropertyModel.fromFirestore).toList();
    } on FirebaseException {
      // Fallback if a composite index on (ownerId, createdAt) is not yet built.
      final fallbackSnapshot = await _properties
          .where('ownerId', isEqualTo: normalizedOwnerId)
          .get();

      final items =
          fallbackSnapshot.docs.map(PropertyModel.fromFirestore).toList()
            ..sort((a, b) {
              final am = a.createdAt.millisecondsSinceEpoch;
              final bm = b.createdAt.millisecondsSinceEpoch;
              return bm.compareTo(am);
            });

      return items;
    }
  }

  // ============================================================
  // CREATE PROPERTY
  // ============================================================

  Future<PropertyModel> createProperty({
    required String ownerId,
    required String name,
    String? address,
    String? description,
    required PropertyType type,
    required int numberOfFloors,
  }) async {
    final normalizedOwnerId = ownerId.trim();
    final normalizedName = name.trim();
    final normalizedAddress = (address ?? '').trim();
    final normalizedDescription = (description ?? '').trim();

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (normalizedName.isEmpty) {
      throw ArgumentError('Property name cannot be empty.');
    }

    if (numberOfFloors < 1) {
      throw ArgumentError('Number of floors must be at least 1.');
    }

    final document = _properties.doc();

    var propertyCode = await _generatePropertyCode(ownerId: normalizedOwnerId);

    // Guard against concurrent creation generating the same code.
    final existingCodeSnap = await _properties
        .where('ownerId', isEqualTo: normalizedOwnerId)
        .where('propertyCode', isEqualTo: propertyCode)
        .limit(1)
        .get();
    if (existingCodeSnap.docs.isNotEmpty) {
      final parsedCurrent =
          int.tryParse(
            RegExp(r'(\d+)$').firstMatch(propertyCode)?.group(1) ?? '',
          ) ??
          0;
      propertyCode = 'PROP-${(parsedCurrent + 1).toString().padLeft(4, '0')}';
    }

    final now = DateTime.now();

    final property = PropertyModel(
      id: document.id,
      propertyCode: propertyCode,
      ownerId: normalizedOwnerId,
      name: normalizedName,
      address: normalizedAddress.isEmpty ? null : normalizedAddress,
      description: normalizedDescription.isEmpty ? null : normalizedDescription,
      type: type,
      status: PropertyStatus.active,
      numberOfFloors: numberOfFloors,
      tenantUserIds: const [],
      createdAt: now,
      updatedAt: now,
    );

    await document.set(property.toFirestore());

    return property;
  }

  // ============================================================
  // UPDATE PROPERTY (NO EXTRA POST-UPDATE READ)
  // ============================================================

  Future<PropertyModel> updateProperty(PropertyModel property) async {
    if (property.numberOfFloors < 1) {
      throw ArgumentError('Number of floors must be at least 1.');
    }

    final propertyId = property.id.trim();
    if (propertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final normalizedName = property.name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('Property name cannot be empty.');
    }

    final normalizedAddress = (property.address ?? '').trim();
    final normalizedDescription = (property.description ?? '').trim();

    final updatedModel = PropertyModel.fromEntity(
      property.copyWith(
        id: propertyId,
        ownerId: property.ownerId.trim(),
        propertyCode: property.propertyCode.trim(),
        name: normalizedName,
        address: normalizedAddress.isEmpty ? null : normalizedAddress,
        description: normalizedDescription.isEmpty
            ? null
            : normalizedDescription,
        updatedAt: DateTime.now(),
      ),
    );

    await _properties.doc(propertyId).update(updatedModel.toFirestore());

    return updatedModel;
  }

  // ============================================================
  // DELETE PROPERTY
  // ============================================================

  Future<void> deleteProperty(String propertyId) async {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      return;
    }

    await _properties.doc(normalizedPropertyId).delete();
  }

  // ============================================================
  // ADD / REMOVE TENANT USER ACCESS
  // ============================================================

  Future<void> addTenantUserToProperty({
    required String propertyId,
    required String tenantUserId,
  }) async {
    final normalizedPropertyId = propertyId.trim();
    final normalizedTenantUserId = tenantUserId.trim();

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (normalizedTenantUserId.isEmpty) {
      throw ArgumentError('Tenant user ID cannot be empty.');
    }

    await _properties.doc(normalizedPropertyId).update({
      'tenantUserIds': FieldValue.arrayUnion([normalizedTenantUserId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeTenantUserFromProperty({
    required String propertyId,
    required String tenantUserId,
  }) async {
    final normalizedPropertyId = propertyId.trim();
    final normalizedTenantUserId = tenantUserId.trim();

    if (normalizedPropertyId.isEmpty || normalizedTenantUserId.isEmpty) {
      return;
    }

    await _properties.doc(normalizedPropertyId).update({
      'tenantUserIds': FieldValue.arrayRemove([normalizedTenantUserId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // GENERATE PROPERTY CODE
  // ============================================================

  Future<String> _generatePropertyCode({required String ownerId}) async {
    final normalizedOwnerId = ownerId.trim();
    if (normalizedOwnerId.isEmpty) {
      return 'PROP-0001';
    }

    List<PropertyModel> candidates = const <PropertyModel>[];
    try {
      final snapshot = await _properties
          .where('ownerId', isEqualTo: normalizedOwnerId)
          .orderBy('createdAt', descending: true)
          .limit(25)
          .get();
      candidates = snapshot.docs.map(PropertyModel.fromFirestore).toList();
    } on FirebaseException {
      final fallbackSnap = await _properties
          .where('ownerId', isEqualTo: normalizedOwnerId)
          .limit(25)
          .get();
      candidates = fallbackSnap.docs.map(PropertyModel.fromFirestore).toList();
    }

    if (candidates.isEmpty) {
      return 'PROP-0001';
    }

    var maxNumber = 0;
    final regex = RegExp(r'(\d+)$');
    for (final item in candidates) {
      final match = regex.firstMatch(item.propertyCode.trim());
      if (match != null) {
        final parsed = int.tryParse(match.group(1) ?? '') ?? 0;
        maxNumber = max(maxNumber, parsed);
      }
    }

    final nextNumber = maxNumber + 1;
    return 'PROP-${nextNumber.toString().padLeft(4, '0')}';
  }
}
