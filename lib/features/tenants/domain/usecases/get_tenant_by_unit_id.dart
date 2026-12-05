import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant.dart';

class GetTenantByUnitId {
  final TenantRepository _repository;

  const GetTenantByUnitId(this._repository);

  Future<Tenant?> call(String unitId) {
    final normalizedUnitId = unitId.trim();
    if (normalizedUnitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    return _repository.getTenantByUnitId(normalizedUnitId);
  }
}
