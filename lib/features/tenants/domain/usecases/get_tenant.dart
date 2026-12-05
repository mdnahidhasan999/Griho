import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant.dart';

class GetTenant {
  final TenantRepository _repository;

  const GetTenant({required this._repository});

  Future<Tenant?> call(String tenantId) {
    final normalizedTenantId = tenantId.trim();
    if (normalizedTenantId.isEmpty) {
      throw ArgumentError('Tenant ID cannot be empty.');
    }

    return _repository.getTenantById(normalizedTenantId);
  }
}
