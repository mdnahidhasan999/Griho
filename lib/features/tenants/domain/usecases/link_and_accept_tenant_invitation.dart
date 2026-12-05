import '../entities/repositories/tenant_invitation_repository.dart';

class LinkAndAcceptTenantInvitation {
  final TenantInvitationRepository _invitationRepository;

  const LinkAndAcceptTenantInvitation({required this._invitationRepository});

  Future<void> call({required String invitationId}) {
    final normalizedInvitationId = invitationId.trim();
    if (normalizedInvitationId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    return _invitationRepository.acceptInvitation(normalizedInvitationId);
  }
}
