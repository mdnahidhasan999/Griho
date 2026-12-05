// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/phone_number_utils.dart';

typedef _JsonMap = Map<String, dynamic>;

class PhoneLookupDataSource {
  final FirebaseFirestore _firestore;

  PhoneLookupDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String _collectionName = 'phone_lookups';

  CollectionReference<_JsonMap> get _phoneLookups {
    return _firestore.collection(_collectionName);
  }

  // ============================================================
  // GET USER DATA BY PHONE
  // ============================================================

  Future<_JsonMap?> getUserByPhone(String phoneNumber) async {
    final normalizedPhone = PhoneNumberUtils.tryNormalize(phoneNumber);
    if (normalizedPhone == null) {
      return null;
    }

    final document = await _phoneLookups.doc(normalizedPhone).get();

    if (!document.exists) {
      return null;
    }

    return document.data();
  }

  // ============================================================
  // SAVE USER PHONE LOOKUP
  // ============================================================

  Future<void> savePhoneLookup({
    required String phoneNumber,
    required String uid,
    required String publicId,
    required String name,
    String? email,
    String? nidNumber,
  }) async {
    final normalizedPhone = PhoneNumberUtils.normalizeAndValidate(phoneNumber);
    final normalizedUid = uid.trim();
    final normalizedPublicId = publicId.trim().toUpperCase();
    final normalizedName = name.trim();
    final normalizedEmail = email?.trim().toLowerCase();
    final normalizedNid = nidNumber?.trim();

    if (normalizedUid.isEmpty) {
      throw ArgumentError('User UID cannot be empty.');
    }

    await _phoneLookups.doc(normalizedPhone).set({
      'uid': normalizedUid,
      'publicId': normalizedPublicId,
      'phoneNumber': normalizedPhone,
      'name': normalizedName,
      'email': (normalizedEmail == null || normalizedEmail.isEmpty)
          ? null
          : normalizedEmail,
      'nidNumber': (normalizedNid == null || normalizedNid.isEmpty)
          ? null
          : normalizedNid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ============================================================
  // DELETE PHONE LOOKUP
  // ============================================================

  Future<void> deletePhoneLookup(String phoneNumber) async {
    final normalizedPhone = PhoneNumberUtils.tryNormalize(phoneNumber);
    if (normalizedPhone == null) {
      return;
    }

    await _phoneLookups.doc(normalizedPhone).delete();
  }
}
