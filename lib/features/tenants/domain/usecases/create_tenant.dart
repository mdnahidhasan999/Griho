import '../entities/create_tenant_request.dart';
import '../entities/repositories/tenant_repository.dart';
import '../entities/tenant.dart';

class CreateTenant {
  final TenantRepository _repository;

  const CreateTenant({required this._repository});

  Future<Tenant> call(CreateTenantRequest request) {
    final normalizedName = request.name.trim();
    final normalizedPhone = request.phone.trim();
    final normalizedPropertyId = request.propertyId.trim();
    final normalizedUnitId = request.unitId.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Tenant name cannot be empty.');
    }

    if (normalizedPhone.isEmpty) {
      throw ArgumentError('Tenant phone number cannot be empty.');
    }

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (normalizedUnitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    final normalizedRequest = request.copyWith(
      name: normalizedName,
      phone: normalizedPhone,
      propertyId: normalizedPropertyId,
      unitId: normalizedUnitId,
      userId: request.userId?.trim(),
      email: request.email?.trim(),
      nidNumber: request.nidNumber?.trim(),
    );

    return _repository.createTenant(normalizedRequest);
  }
}
