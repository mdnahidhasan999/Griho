import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/current_user_service.dart';
import '../../domain/entities/tenant.dart';
import '../controllers/tenant_controller.dart';

final tenantByPhoneProvider = FutureProvider.family<Tenant?, String>((
  ref,
  phone,
) async {
  final normalizedPhone = phone.trim();
  if (normalizedPhone.isEmpty) {
    return null;
  }

  final repository = ref.watch(tenantRepositoryProvider);
  final ownerId = CurrentUserService().requiredUid;

  return repository.findTenantByPhone(phone: normalizedPhone, ownerId: ownerId);
});
