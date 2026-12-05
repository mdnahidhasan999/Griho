import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant.dart';

class GetActiveTenantsByUnitId {
  final TenantRepository _repository;

  const GetActiveTenantsByUnitId(this._repository);

  Future<List<Tenant>> call(String unitId) {
    final normalizedUnitId = unitId.trim();
    if (normalizedUnitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    return _repository.getActiveTenantsByUnitId(normalizedUnitId);
  }
}
