import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/tenant.dart';
import '../controllers/tenant_controller.dart';

final propertyTenantsProvider = FutureProvider.family<List<Tenant>, String>((
  ref,
  propertyId,
) async {
  final normalizedPropertyId = propertyId.trim();
  if (normalizedPropertyId.isEmpty) {
    return const <Tenant>[];
  }

  final repository = ref.watch(tenantRepositoryProvider);
  final tenants = await repository.getTenantsByPropertyId(normalizedPropertyId);

  return List.unmodifiable(tenants);
});
