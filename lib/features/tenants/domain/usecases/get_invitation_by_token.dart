import '../entities/repositories/tenant_invitation_repository.dart';
import '../entities/tenant_invitation.dart';

class GetInvitationByToken {
  final TenantInvitationRepository _repository;

  const GetInvitationByToken({required this._repository});

  Future<TenantInvitation?> call(String token) {
    final normalizedToken = token.trim();
    if (normalizedToken.isEmpty) {
      throw ArgumentError('Invitation token cannot be empty.');
    }

    return _repository.getInvitationByToken(normalizedToken);
  }
}
