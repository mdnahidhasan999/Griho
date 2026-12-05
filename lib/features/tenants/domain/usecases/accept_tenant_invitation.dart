import '../entities/repositories/tenant_invitation_repository.dart';

class AcceptTenantInvitation {
  final TenantInvitationRepository _repository;

  const AcceptTenantInvitation({required this._repository});

  Future<void> call(String invitationId) {
    final normalizedId = invitationId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    return _repository.acceptInvitation(normalizedId);
  }
}
