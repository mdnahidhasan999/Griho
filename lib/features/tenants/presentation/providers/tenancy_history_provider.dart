import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/tenancy_history_datasource.dart';
import '../../data/repositories/tenancy_history_repository_impl.dart';
import '../../domain/entities/repositories/tenancy_history_repository.dart';
import '../../domain/entities/tenancy_history.dart';
import '../../domain/usecases/get_my_tenancy_history.dart';
import '../../domain/usecases/get_tenant_history.dart';
import '../../domain/usecases/get_unit_history.dart';

final tenancyHistoryDataSourceProvider = Provider<TenancyHistoryDataSource>((
  ref,
) {
  return TenancyHistoryDataSource();
});

final tenancyHistoryRepositoryProvider = Provider<TenancyHistoryRepository>((
  ref,
) {
  return TenancyHistoryRepositoryImpl(
    dataSource: ref.watch(tenancyHistoryDataSourceProvider),
  );
});

// ============================================================================
// TENANT HISTORY
// ============================================================================

final getTenantHistoryProvider = Provider<GetTenantHistory>((ref) {
  return GetTenantHistory(
    repository: ref.watch(tenancyHistoryRepositoryProvider),
  );
});

final tenantHistoryProvider =
    FutureProvider.family<
      List<TenancyHistory>,
      ({String tenantId, String ownerId})
    >((ref, args) async {
      final getTenantHistory = ref.watch(getTenantHistoryProvider);
      final history = await getTenantHistory(
        tenantId: args.tenantId,
        ownerId: args.ownerId,
      );

      return List.unmodifiable(history);
    });

// ============================================================================
// UNIT HISTORY
// ============================================================================

final getUnitHistoryProvider = Provider<GetUnitHistory>((ref) {
  return GetUnitHistory(
    repository: ref.watch(tenancyHistoryRepositoryProvider),
  );
});

final unitHistoryProvider =
    FutureProvider.family<
      List<TenancyHistory>,
      ({String unitId, String ownerId})
    >((ref, args) async {
      final getUnitHistory = ref.watch(getUnitHistoryProvider);
      final history = await getUnitHistory(
        unitId: args.unitId,
        ownerId: args.ownerId,
      );

      return List.unmodifiable(history);
    });

// ============================================================================
// MY TENANCY HISTORY — TENANT SIDE
// ============================================================================

final getMyTenancyHistoryProvider = Provider<GetMyTenancyHistory>((ref) {
  return GetMyTenancyHistory(
    repository: ref.watch(tenancyHistoryRepositoryProvider),
  );
});

final myTenancyHistoryProvider =
    FutureProvider.family<List<TenancyHistory>, String>((
      ref,
      tenantUserId,
    ) async {
      final getMyTenancyHistory = ref.watch(getMyTenancyHistoryProvider);
      final history = await getMyTenancyHistory(tenantUserId: tenantUserId);

      return List.unmodifiable(history);
    });
