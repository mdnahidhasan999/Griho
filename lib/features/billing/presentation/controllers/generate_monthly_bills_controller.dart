// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/billing_rule.dart';
import '../../domain/entities/monthly_bill.dart';
import '../../domain/usecases/generate_monthly_bills.dart';
import '../providers/monthly_bill_generation_provider.dart';
import '../providers/monthly_bill_provider.dart';

final generateMonthlyBillsControllerProvider =
    NotifierProvider<
      GenerateMonthlyBillsController,
      AsyncValue<List<MonthlyBill>>
    >(GenerateMonthlyBillsController.new);

class GenerateMonthlyBillsController
    extends Notifier<AsyncValue<List<MonthlyBill>>> {
  @override
  AsyncValue<List<MonthlyBill>> build() => const AsyncValue.data([]);

  Future<List<MonthlyBill>> generate({
    required String ownerId,
    required String propertyId,
    required List<MonthlyBillTarget> targets,
    required DateTime billingPeriodStart,
    required DateTime billingPeriodEnd,
    required DateTime dueDate,
    BillingValueType? onlyValueType,
  }) async {
    state = const AsyncValue.loading();

    final normalizedOwnerId = ownerId.trim();
    final normalizedPropertyId = propertyId.trim();
    final normalizedPeriodStart = DateTime(
      billingPeriodStart.year,
      billingPeriodStart.month,
      1,
    );

    try {
      final generateMonthlyBills = ref.read(generateMonthlyBillsProvider);

      final bills = await generateMonthlyBills(
        ownerId: ownerId,
        propertyId: propertyId,
        targets: targets,
        billingPeriodStart: billingPeriodStart,
        billingPeriodEnd: billingPeriodEnd,
        dueDate: dueDate,
        onlyValueType: onlyValueType,
      );

      if (!ref.mounted) {
        return bills;
      }

      state = AsyncValue.data(bills);

      if (bills.isNotEmpty) {
        ref.invalidate(
          monthlyBillsByPropertyAndPeriodProvider((
            ownerId: normalizedOwnerId,
            propertyId: normalizedPropertyId,
            billingPeriodStart: normalizedPeriodStart,
          )),
        );
        ref.invalidate(
          propertyMonthlyBillHistoryProvider((
            ownerId: normalizedOwnerId,
            propertyId: normalizedPropertyId,
          )),
        );
      }

      return bills;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncValue.error(error, stackTrace);
      }
      rethrow;
    }
  }

  void reset() {
    if (!ref.mounted) {
      return;
    }
    state = const AsyncValue.data([]);
  }
}
