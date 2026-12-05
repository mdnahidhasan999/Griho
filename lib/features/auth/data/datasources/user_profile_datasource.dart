// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/phone_number_utils.dart';
import '../models/app_user_model.dart';

typedef JsonMap = Map<String, dynamic>;

class UserProfileDataSource {
  static const Set<String> _allowedRoles = {
    'owner',
    'tenant',
    'manager',
    'caretaker',
    'electrician',
  };

  final FirebaseFirestore _firestore;

  UserProfileDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<JsonMap> get _usersCollection =>
      _firestore.collection('users');

  CollectionReference<JsonMap> get _phoneLookupsCollection =>
      _firestore.collection('phone_lookups');

  CollectionReference<JsonMap> get _publicIdsCollection =>
      _firestore.collection('public_ids');

  String? _normalizeOptional(String? value, {bool lowercase = false}) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return lowercase ? trimmed.toLowerCase() : trimmed;
  }

  String _normalizePublicId(String? value) {
    final cleaned = value?.trim().toUpperCase() ?? '';
    if (cleaned.isEmpty || cleaned.contains('/')) {
      return '';
    }
    return cleaned;
  }

  void _addLookupWritesToBatch({
    required WriteBatch batch,
    required AppUserModel user,
  }) {
    final normalizedPhone = PhoneNumberUtils.tryNormalize(user.phoneNumber);
    final normalizedPublicId = _normalizePublicId(user.publicId);
    final normalizedName = user.name.trim();
    final normalizedEmail = _normalizeOptional(user.email, lowercase: true);

    if (normalizedPhone != null) {
      batch.set(_phoneLookupsCollection.doc(normalizedPhone), {
        'phoneNumber': normalizedPhone,
        'uid': user.uid,
        'publicId': normalizedPublicId,
        'name': normalizedName,
        'email': normalizedEmail,
        'createdAt': Timestamp.fromDate(user.createdAt),
        'updatedAt': Timestamp.fromDate(user.updatedAt),
      }, SetOptions(merge: true));
    }

    if (normalizedPublicId.isNotEmpty) {
      batch.set(_publicIdsCollection.doc(normalizedPublicId), {
        'publicId': normalizedPublicId,
        'uid': user.uid,
        'createdBy': user.uid,
        'name': normalizedName,
        'phoneNumber': normalizedPhone,
        'email': normalizedEmail,
        'createdAt': Timestamp.fromDate(user.createdAt),
        'updatedAt': Timestamp.fromDate(user.updatedAt),
      }, SetOptions(merge: true));
    }
  }

  Future<AppUserModel?> getUserByUid(String uid) async {
    final normalizedUid = uid.trim();
    if (normalizedUid.isEmpty) {
      return null;
    }

    final document = await _usersCollection.doc(normalizedUid).get();

    if (!document.exists) {
      return null;
    }

    return AppUserModel.fromFirestore(document);
  }

  Future<void> createUser(AppUserModel user) async {
    final normalizedUid = user.uid.trim();
    if (normalizedUid.isEmpty) {
      throw ArgumentError('User UID cannot be empty.');
    }

    final userDocument = _usersCollection.doc(normalizedUid);
    final batch = _firestore.batch();

    batch.set(userDocument, user.toFirestore());
    _addLookupWritesToBatch(batch: batch, user: user);

    await batch.commit();
  }

  Future<void> updateUser(AppUserModel user) async {
    final normalizedUid = user.uid.trim();
    if (normalizedUid.isEmpty) {
      throw ArgumentError('User UID cannot be empty.');
    }

    final userDocument = _usersCollection.doc(normalizedUid);
    final batch = _firestore.batch();

    batch.update(userDocument, user.toFirestore());
    _addLookupWritesToBatch(batch: batch, user: user);

    await batch.commit();
  }

  /// Updates only the fields a user is allowed to change on their profile.
  Future<void> updateProfile({
    required String uid,
    required String publicId,
    required String? phoneNumber,
    required String name,
    required String? email,
    required String? photoUrl,
    String? nidNumber,
  }) async {
    final normalizedUid = uid.trim();
    if (normalizedUid.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    final normalizedName = name.trim();
    final normalizedEmail = _normalizeOptional(email, lowercase: true);
    final normalizedPhotoUrl = _normalizeOptional(photoUrl);
    final normalizedNid = _normalizeOptional(nidNumber);

    final userDocument = _usersCollection.doc(normalizedUid);

    await userDocument.update({
      'name': normalizedName,
      'email': normalizedEmail,
      'photoUrl': normalizedPhotoUrl,
      'nidNumber': normalizedNid,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      final JsonMap contact = {
        if (normalizedEmail != null) 'email': normalizedEmail,
        if (normalizedNid != null) 'nidNumber': normalizedNid,
      };

      if (contact.isNotEmpty) {
        final linkedTenants = await _firestore
            .collection('tenants')
            .where('userId', isEqualTo: normalizedUid)
            .limit(50)
            .get();

        if (linkedTenants.docs.isNotEmpty) {
          final tenantBatch = _firestore.batch();
          for (final tenantDocument in linkedTenants.docs) {
            tenantBatch.update(tenantDocument.reference, {
              ...contact,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          await tenantBatch.commit();
        }
      }
    } catch (_) {
      // Best-effort resident contact sync.
    }

    try {
      final batch = _firestore.batch();
      final normalizedPhone = PhoneNumberUtils.tryNormalize(phoneNumber);
      final normalizedPublicId = _normalizePublicId(publicId);
      var hasWrites = false;

      if (normalizedPhone != null) {
        batch.set(_phoneLookupsCollection.doc(normalizedPhone), {
          'phoneNumber': normalizedPhone,
          'uid': normalizedUid,
          'publicId': normalizedPublicId,
          'name': normalizedName,
          'email': normalizedEmail,
          'nidNumber': normalizedNid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        hasWrites = true;
      }

      if (normalizedPublicId.isNotEmpty) {
        batch.set(_publicIdsCollection.doc(normalizedPublicId), {
          'publicId': normalizedPublicId,
          'uid': normalizedUid,
          'createdBy': normalizedUid,
          'name': normalizedName,
          'email': normalizedEmail,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        hasWrites = true;
      }

      if (hasWrites) {
        await batch.commit();
      }
    } catch (_) {
      // Best-effort lookup sync.
    }
  }

  Future<void> saveOwnerRole(String uid) async {
    final normalizedUid = uid.trim();

    if (normalizedUid.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    final userDocument = _usersCollection.doc(normalizedUid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);

      if (!snapshot.exists) {
        throw StateError('User profile does not exist.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('User profile data is unavailable.');
      }

      final phoneNumber = data['phoneNumber'];

      if (phoneNumber is! String || phoneNumber.trim().isEmpty) {
        throw StateError('Complete your profile before selecting a role.');
      }

      final rawRoles = data['availableRoles'];
      final existingRoles = rawRoles is List
          ? rawRoles
                .whereType<String>()
                .map((value) => value.trim().toLowerCase())
                .where((value) => value.isNotEmpty)
                .toSet()
          : <String>{};

      if (existingRoles.contains('owner') &&
          data['defaultDashboard'] == 'owner') {
        return;
      }

      existingRoles.add('owner');

      transaction.update(userDocument, {
        'availableRoles': existingRoles.toList(),
        'defaultDashboard': 'owner',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateDefaultDashboard({
    required String uid,
    required String role,
  }) async {
    final normalizedUid = uid.trim();
    final normalizedRole = role.trim().toLowerCase();

    if (normalizedUid.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    if (!_allowedRoles.contains(normalizedRole)) {
      throw ArgumentError('Invalid dashboard role.');
    }

    final userDocument = _usersCollection.doc(normalizedUid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);

      if (!snapshot.exists) {
        throw StateError('User profile does not exist.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('User profile data is unavailable.');
      }

      final rawRoles = data['availableRoles'];

      final availableRoles = rawRoles is List
          ? rawRoles
                .whereType<String>()
                .map((value) => value.trim().toLowerCase())
                .toSet()
          : <String>{};

      if (!availableRoles.contains(normalizedRole)) {
        throw StateError('You are not authorized to use this dashboard.');
      }

      final phoneNumber = data['phoneNumber'];

      if (phoneNumber is! String || phoneNumber.trim().isEmpty) {
        throw StateError(
          'Complete your profile before changing the default dashboard.',
        );
      }

      if (data['defaultDashboard'] == normalizedRole) {
        return;
      }

      transaction.update(userDocument, {
        'defaultDashboard': normalizedRole,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> saveInitialRole(String uid, String role) async {
    final normalizedUid = uid.trim();
    final normalizedRole = role.trim().toLowerCase();

    if (normalizedUid.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    if (!_allowedRoles.contains(normalizedRole)) {
      throw ArgumentError.value(role, 'role');
    }

    final userDocument = _usersCollection.doc(normalizedUid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);

      if (!snapshot.exists) {
        throw StateError('User profile does not exist.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('User profile data is unavailable.');
      }

      final phoneNumber = data['phoneNumber'];

      if (phoneNumber is! String || phoneNumber.trim().isEmpty) {
        throw StateError('Complete your profile before selecting a role.');
      }

      final rawRoles = data['availableRoles'];

      final existingRoles = rawRoles is List
          ? rawRoles
                .whereType<String>()
                .map((value) => value.trim().toLowerCase())
                .where((value) => value.isNotEmpty)
                .toSet()
          : <String>{};

      final rawDashboard = data['defaultDashboard'];

      final hasExistingRole =
          existingRoles.isNotEmpty ||
          (rawDashboard is String && rawDashboard.trim().isNotEmpty);

      if (hasExistingRole) {
        throw StateError('A role has already been selected for this profile.');
      }

      transaction.update(userDocument, {
        'availableRoles': [normalizedRole],
        'defaultDashboard': normalizedRole,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<AppUserModel?> getUserByPublicId(String publicId) async {
    final normalizedPublicId = _normalizePublicId(publicId);

    if (normalizedPublicId.isEmpty) {
      return null;
    }

    final lookupDoc = await _publicIdsCollection.doc(normalizedPublicId).get();
    final lookupUid = lookupDoc.data()?['uid'];
    if (lookupUid is String && lookupUid.trim().isNotEmpty) {
      return getUserByUid(lookupUid);
    }

    final query = await _usersCollection
        .where('publicId', isEqualTo: normalizedPublicId)
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      return null;
    }

    return AppUserModel.fromFirestore(query.docs.first);
  }

  Future<AppUserModel?> getUserByPhone(String phoneNumber) async {
    final normalizedPhone = PhoneNumberUtils.tryNormalize(phoneNumber);

    if (normalizedPhone == null) {
      return null;
    }

    final lookupDocument = await _phoneLookupsCollection
        .doc(normalizedPhone)
        .get();

    if (!lookupDocument.exists) {
      return null;
    }

    final lookupData = lookupDocument.data();

    if (lookupData == null) {
      return null;
    }

    final uid = lookupData['uid'];

    if (uid is! String || uid.trim().isEmpty) {
      return null;
    }

    return getUserByUid(uid);
  }
}
