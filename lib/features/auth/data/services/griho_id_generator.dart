// noinspection SpellCheckingInspection
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GrihoIdGenerator {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;
  final Random _random;

  GrihoIdGenerator({
    FirebaseFirestore? firestore,
    FirebaseAuth? firebaseAuth,
    Random? random,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
       _random = random ?? Random.secure();

  static const String _collectionName = 'public_ids';
  static const String _prefix = 'GRI-';
  static const String _characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const int _idLength = 8;
  static const int _maxAttempts = 10;

  // ==========================================================================
  // GENERATE AND RESERVE
  // ==========================================================================

  Future<String> generateAndReserve() async {
    final currentUser = _firebaseAuth.currentUser;

    if (currentUser == null) {
      throw StateError(
        'A Firebase authenticated user is required to generate a Griho ID.',
      );
    }

    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      final publicId = _generateId();
      final reservationRef = _firestore
          .collection(_collectionName)
          .doc(publicId);

      try {
        final reserved = await _firestore.runTransaction<bool>((
          transaction,
        ) async {
          final snapshot = await transaction.get(reservationRef);

          if (snapshot.exists) {
            return false;
          }

          transaction.set(reservationRef, {
            'publicId': publicId,
            'uid': currentUser.uid,
            'createdBy': currentUser.uid,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          return true;
        });

        if (reserved) {
          return publicId;
        }
      } on FirebaseException catch (e) {
        if (e.code == 'already-exists' || e.code == 'aborted') {
          continue;
        }
        rethrow;
      }
    }

    throw StateError(
      'Unable to generate a unique Griho ID after $_maxAttempts attempts.',
    );
  }

  // ==========================================================================
  // RELEASE RESERVATION
  // ==========================================================================

  Future<void> releaseReservation(String publicId) async {
    final currentUser = _firebaseAuth.currentUser;

    if (currentUser == null) {
      return;
    }

    final normalizedPublicId = publicId.trim().toUpperCase();

    if (normalizedPublicId.isEmpty || normalizedPublicId.contains('/')) {
      return;
    }

    final reservationRef = _firestore
        .collection(_collectionName)
        .doc(normalizedPublicId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reservationRef);

      if (!snapshot.exists) {
        return;
      }

      final data = snapshot.data();

      if (data == null || data['createdBy'] != currentUser.uid) {
        return;
      }

      transaction.delete(reservationRef);
    });
  }

  // ==========================================================================
  // GENERATE ID
  // ==========================================================================

  String _generateId() {
    final buffer = StringBuffer(_prefix);

    for (var i = 0; i < _idLength; i++) {
      final index = _random.nextInt(_characters.length);
      buffer.write(_characters[index]);
    }

    return buffer.toString();
  }
}
