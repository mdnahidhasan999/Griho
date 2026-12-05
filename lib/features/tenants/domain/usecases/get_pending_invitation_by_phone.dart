import '../entities/repositories/tenant_invitation_repository.dart';
import '../entities/tenant_invitation.dart';

class GetPendingInvitationByPhone {
  final TenantInvitationRepository _repository;

  const GetPendingInvitationByPhone({required this._repository});

  Future<TenantInvitation?> call(String phone) {
    final normalizedPhone = phone.trim();
    if (normalizedPhone.isEmpty) {
      throw ArgumentError('Phone number cannot be empty.');
    }

    return _repository.getPendingInvitationByPhone(normalizedPhone);
  }
}
