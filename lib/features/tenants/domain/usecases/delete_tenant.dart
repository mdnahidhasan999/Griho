import '../entities/repositories/tenant_repository.dart';

class DeleteTenant {
  final TenantRepository _repository;

  const DeleteTenant({required this._repository});

  Future<void> call(String tenantId) {
    final normalizedId = tenantId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Tenant ID cannot be empty.');
    }

    return _repository.deleteTenant(normalizedId);
  }
}
