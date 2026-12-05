// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/invitation_model.dart';

typedef JsonMap = Map<String, dynamic>;

class InvitationDataSource {
  static const int _pendingQueryLimit = 50;

  final FirebaseFirestore _firestore;

  InvitationDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<JsonMap> get _invitationsCollection {
    return _firestore.collection('invitations');
  }

  Future<void> createInvitation(InvitationModel invitation) async {
    final normalizedId = invitation.id.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    await _invitationsCollection
        .doc(normalizedId)
        .set(invitation.toFirestore());
  }

  Future<InvitationModel?> getInvitationById(String invitationId) async {
    final normalizedId = invitationId.trim();
    if (normalizedId.isEmpty) {
      return null;
    }

    final document = await _invitationsCollection.doc(normalizedId).get();

    if (!document.exists) {
      return null;
    }

    return InvitationModel.fromFirestore(document);
  }

  Future<InvitationModel?> getPendingInvitationByCode(
    String invitationCode,
  ) async {
    final normalizedCode = invitationCode.trim();
    if (normalizedCode.isEmpty) {
      return null;
    }

    final query = await _invitationsCollection
        .where('invitationCode', isEqualTo: normalizedCode)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      return null;
    }

    return InvitationModel.fromFirestore(query.docs.first);
  }

  Future<List<InvitationModel>> getPendingInvitationsForUser({
    required String userId,
    required String phoneNumber,
  }) async {
    final normalizedUid = userId.trim();
    final normalizedPhone = phoneNumber.trim();

    if (normalizedUid.isEmpty && normalizedPhone.isEmpty) {
      return const <InvitationModel>[];
    }

    final queries = <Future<QuerySnapshot<JsonMap>>>[
      if (normalizedUid.isNotEmpty)
        _invitationsCollection
            .where('targetUserId', isEqualTo: normalizedUid)
            .where('status', isEqualTo: 'pending')
            .limit(_pendingQueryLimit)
            .get(),
      if (normalizedPhone.isNotEmpty)
        _invitationsCollection
            .where('targetPhoneNumber', isEqualTo: normalizedPhone)
            .where('status', isEqualTo: 'pending')
            .limit(_pendingQueryLimit)
            .get(),
    ];

    final snapshots = await Future.wait(queries);
    final uniqueById = <String, InvitationModel>{};

    for (final snapshot in snapshots) {
      for (final document in snapshot.docs) {
        uniqueById.putIfAbsent(
          document.id,
          () => InvitationModel.fromFirestore(document),
        );
      }
    }

    return uniqueById.values.toList();
  }

  Future<void> updateInvitation(InvitationModel invitation) async {
    final normalizedId = invitation.id.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    await _invitationsCollection
        .doc(normalizedId)
        .update(invitation.toFirestore());
  }
}
