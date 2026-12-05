import '../entities/repositories/tenant_invitation_repository.dart';

class CancelTenantInvitation {
  final TenantInvitationRepository _repository;

  const CancelTenantInvitation({required this._repository});

  Future<void> call(String invitationId) {
    final normalizedId = invitationId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    return _repository.cancelInvitation(normalizedId);
  }
}
