import '../entities/repositories/tenant_invitation_repository.dart';

class ExpireTenantInvitation {
  final TenantInvitationRepository _repository;

  const ExpireTenantInvitation({required this._repository});

  Future<void> call(String invitationId) {
    final normalizedId = invitationId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    return _repository.expireInvitation(normalizedId);
  }
}
