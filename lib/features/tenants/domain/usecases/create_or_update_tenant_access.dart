import '../entities/repositories/tenant_access_repository.dart';
import '../entities/tenant_access.dart';

class CreateOrUpdateTenantAccess {
  final TenantAccessRepository _repository;

  const CreateOrUpdateTenantAccess(this._repository);

  Future<void> call(TenantAccess access) async {
    final normalizedId = access.id.trim();
    final normalizedUserId = access.userId.trim();
    final normalizedTenantId = access.tenantId.trim();
    final normalizedOwnerId = access.ownerId.trim();
    final normalizedPropertyId = access.propertyId.trim();
    final normalizedUnitId = access.unitId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError('Tenant access ID cannot be empty.');
    }

    if (normalizedUserId.isEmpty) {
      throw ArgumentError('Tenant user ID cannot be empty.');
    }

    if (normalizedTenantId.isEmpty) {
      throw ArgumentError('Tenant ID cannot be empty.');
    }

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (normalizedUnitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    final rawInvitationId = access.invitationId;
    final normalizedInvitationId = rawInvitationId?.trim();

    if (rawInvitationId != null && normalizedInvitationId!.isEmpty) {
      throw ArgumentError('Invitation ID cannot be empty.');
    }

    if (normalizedId != normalizedUserId) {
      throw ArgumentError('Tenant access document ID must match the user ID.');
    }

    final normalizedAccess = access.copyWith(
      id: normalizedId,
      userId: normalizedUserId,
      tenantId: normalizedTenantId,
      ownerId: normalizedOwnerId,
      propertyId: normalizedPropertyId,
      unitId: normalizedUnitId,
      invitationId: normalizedInvitationId,
    );

    await _repository.createOrUpdateTenantAccess(normalizedAccess);
  }
}
