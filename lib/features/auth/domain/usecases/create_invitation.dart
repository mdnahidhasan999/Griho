// noinspection SpellCheckingInspection
import '../entities/invitation.dart';
import '../entities/invitation_role.dart';
import '../entities/invitation_status.dart';
import '../repositories/invitation_repository.dart';

class CreateInvitation {
  final InvitationRepository _repository;

  const CreateInvitation({required this._repository});

  Future<void> call(Invitation invitation) async {
    if (invitation.role != InvitationRole.manager &&
        invitation.role != InvitationRole.caretaker) {
      throw ArgumentError('Only manager or caretaker invitations are allowed.');
    }

    if (invitation.id.trim().isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    if (invitation.propertyId.trim().isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final invitedBy = invitation.invitedByUserId.trim();
    if (invitedBy.isEmpty) {
      throw ArgumentError('Inviter user ID cannot be empty.');
    }

    if (invitation.invitationCode.trim().isEmpty) {
      throw ArgumentError('Invitation code cannot be empty.');
    }

    if (invitation.status != InvitationStatus.pending) {
      throw ArgumentError('New invitations must have a pending status.');
    }

    if (!invitation.expiresAt.isAfter(invitation.createdAt)) {
      throw ArgumentError(
        'Invitation expiry time must be after creation time.',
      );
    }

    final targetUserId = invitation.targetUserId?.trim();
    if (targetUserId != null &&
        targetUserId.isNotEmpty &&
        targetUserId == invitedBy) {
      throw ArgumentError('A user cannot invite themselves.');
    }

    await _repository.createInvitation(invitation);
  }
}
