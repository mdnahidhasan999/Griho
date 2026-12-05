// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rents/domain/entities/monthly_rent.dart';
import '../../data/datasources/monthly_bill_datasource.dart';
import '../../data/repositories/monthly_bill_repository_impl.dart';
import '../../domain/entities/monthly_bill.dart';
import '../../domain/repositories/monthly_bill_repository.dart';

DateTime _normalizeMonthStart(DateTime date) =>
    DateTime(date.year, date.month, 1);

final monthlyBillDataSourceProvider = Provider<MonthlyBillDataSource>((ref) {
  return MonthlyBillDataSource();
});

final monthlyBillRepositoryProvider = Provider<MonthlyBillRepository>((ref) {
  return MonthlyBillRepositoryImpl(
    dataSource: ref.read(monthlyBillDataSourceProvider),
  );
});

// ============================================================================
// BILL BY ID
// ============================================================================

final monthlyBillByIdProvider = FutureProvider.family<MonthlyBill?, String>((
  ref,
  billId,
) async {
  final repository = ref.read(monthlyBillRepositoryProvider);
  return repository.getMonthlyBillById(billId: billId.trim());
});

// ============================================================================
// UNIT + PERIOD
// ============================================================================

final monthlyBillsByUnitAndPeriodProvider =
    FutureProvider.family<
      List<MonthlyBill>,
      ({String ownerId, String unitId, DateTime billingPeriodStart})
    >((ref, params) async {
      final repository = ref.read(monthlyBillRepositoryProvider);
      return repository.getMonthlyBillsByUnitAndPeriod(
        ownerId: params.ownerId.trim(),
        unitId: params.unitId.trim(),
        billingPeriodStart: _normalizeMonthStart(params.billingPeriodStart),
      );
    });

// ============================================================================
// TENANT + PERIOD
// ============================================================================

final monthlyBillsByTenantAndPeriodProvider =
    FutureProvider.family<
      List<MonthlyBill>,
      ({String tenantUserId, DateTime billingPeriodStart})
    >((ref, params) async {
      final repository = ref.read(monthlyBillRepositoryProvider);
      return repository.getMonthlyBillsByTenantAndPeriod(
        tenantUserId: params.tenantUserId.trim(),
        billingPeriodStart: _normalizeMonthStart(params.billingPeriodStart),
      );
    });

// ============================================================================
// TENANT RENT + PERIOD
// ============================================================================

final monthlyRentsByTenantAndPeriodProvider =
    FutureProvider.family<
      List<MonthlyRent>,
      ({String tenantUserId, DateTime billingPeriodStart})
    >((ref, params) async {
      final repository = ref.read(monthlyBillRepositoryProvider);

      return repository.getMonthlyRentsByTenantAndPeriod(
        tenantUserId: params.tenantUserId.trim(),
        billingPeriodStart: _normalizeMonthStart(params.billingPeriodStart),
      );
    });

// ============================================================================
// TENANT BILL HISTORY
// ============================================================================

final tenantMonthlyBillHistoryProvider =
    FutureProvider.family<List<MonthlyBill>, String>((ref, tenantUserId) async {
      final repository = ref.read(monthlyBillRepositoryProvider);
      return repository.getMonthlyBillHistoryByTenantUserId(
        tenantUserId: tenantUserId.trim(),
      );
    });

// ============================================================================
// PROPERTY + PERIOD
// ============================================================================

final monthlyBillsByPropertyAndPeriodProvider =
    FutureProvider.family<
      List<MonthlyBill>,
      ({String ownerId, String propertyId, DateTime billingPeriodStart})
    >((ref, params) async {
      final repository = ref.read(monthlyBillRepositoryProvider);
      return repository.getMonthlyBillsByPropertyAndPeriod(
        ownerId: params.ownerId.trim(),
        propertyId: params.propertyId.trim(),
        billingPeriodStart: _normalizeMonthStart(params.billingPeriodStart),
      );
    });

// ============================================================================
// PROPERTY BILL HISTORY
// ============================================================================

final propertyMonthlyBillHistoryProvider =
    FutureProvider.family<
      List<MonthlyBill>,
      ({String ownerId, String propertyId})
    >((ref, params) async {
      final repository = ref.read(monthlyBillRepositoryProvider);
      return repository.getMonthlyBillHistoryByPropertyId(
        ownerId: params.ownerId.trim(),
        propertyId: params.propertyId.trim(),
      );
    });
