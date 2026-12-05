import '../entities/repositories/tenant_invitation_repository.dart';
import '../entities/tenant_invitation.dart';

class GetTenantInvitation {
  final TenantInvitationRepository _repository;

  const GetTenantInvitation({required this._repository});

  Future<TenantInvitation?> call(String invitationId) {
    final normalizedId = invitationId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    return _repository.getInvitationById(normalizedId);
  }
}
