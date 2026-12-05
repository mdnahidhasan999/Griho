import '../entities/repositories/tenant_repository.dart';

class CleanupDuplicateActiveTenants {
  final TenantRepository _repository;

  const CleanupDuplicateActiveTenants(this._repository);

  Future<void> call({
    required String unitId,
    required String ownerId,
    required String keepTenantId,
  }) {
    final normalizedUnitId = unitId.trim();
    final normalizedOwnerId = ownerId.trim();
    final normalizedKeepTenantId = keepTenantId.trim();

    if (normalizedUnitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (normalizedKeepTenantId.isEmpty) {
      throw ArgumentError('Keep tenant ID cannot be empty.');
    }

    return _repository.cleanupDuplicateActiveTenants(
      unitId: normalizedUnitId,
      ownerId: normalizedOwnerId,
      keepTenantId: normalizedKeepTenantId,
    );
  }
}
