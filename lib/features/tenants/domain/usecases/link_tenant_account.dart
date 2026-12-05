import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant.dart';

class LinkTenantAccount {
  final TenantRepository _repository;

  const LinkTenantAccount({required this._repository});

  Future<Tenant> call({required String tenantId, required String userId}) {
    final normalizedTenantId = tenantId.trim();
    if (normalizedTenantId.isEmpty) {
      throw ArgumentError('Tenant ID cannot be empty.');
    }

    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    return _repository.linkTenantAccount(
      tenantId: normalizedTenantId,
      userId: normalizedUserId,
    );
  }
}
