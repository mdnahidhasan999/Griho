// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/monthly_bill.dart';
import '../../domain/usecases/generate_monthly_bills.dart';
import 'billing_rule_provider.dart';
import 'monthly_bill_provider.dart';

final generateMonthlyBillsProvider = Provider<GenerateMonthlyBills>((ref) {
  final billingRuleRepository = ref.read(billingRuleRepositoryProvider);
  final monthlyBillRepository = ref.read(monthlyBillRepositoryProvider);

  return GenerateMonthlyBills(
    billingRuleRepository: billingRuleRepository,
    monthlyBillRepository: monthlyBillRepository,
  );
});

/// Generates monthly bills for a property.
///
/// The targets should contain only active tenant/unit
/// combinations that should receive monthly bills.
final generatePropertyMonthlyBillsProvider =
    FutureProvider.family<List<MonthlyBill>, GenerateMonthlyBillsParams>((
      ref,
      params,
    ) async {
      final generateMonthlyBills = ref.read(generateMonthlyBillsProvider);

      return generateMonthlyBills(
        ownerId: params.ownerId.trim(),
        propertyId: params.propertyId.trim(),
        targets: params.targets,
        billingPeriodStart: params.billingPeriodStart,
        billingPeriodEnd: params.billingPeriodEnd,
        dueDate: params.dueDate,
      );
    });

class GenerateMonthlyBillsParams {
  final String ownerId;
  final String propertyId;

  final List<MonthlyBillTarget> targets;

  final DateTime billingPeriodStart;
  final DateTime billingPeriodEnd;
  final DateTime dueDate;

  const GenerateMonthlyBillsParams({
    required this.ownerId,
    required this.propertyId,
    required this.targets,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.dueDate,
  });

  GenerateMonthlyBillsParams copyWith({
    String? ownerId,
    String? propertyId,
    List<MonthlyBillTarget>? targets,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
  }) {
    return GenerateMonthlyBillsParams(
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      targets: targets ?? this.targets,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      dueDate: dueDate ?? this.dueDate,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is GenerateMonthlyBillsParams &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        _listEquals(other.targets, targets) &&
        other.billingPeriodStart == billingPeriodStart &&
        other.billingPeriodEnd == billingPeriodEnd &&
        other.dueDate == dueDate;
  }

  @override
  int get hashCode => Object.hash(
    ownerId,
    propertyId,
    Object.hashAll(targets),
    billingPeriodStart,
    billingPeriodEnd,
    dueDate,
  );

  @override
  String toString() {
    return 'GenerateMonthlyBillsParams('
        'ownerId: $ownerId, '
        'propertyId: $propertyId, '
        'targets: ${targets.length}, '
        'billingPeriodStart: ${billingPeriodStart.toIso8601String()}, '
        'billingPeriodEnd: ${billingPeriodEnd.toIso8601String()}, '
        'dueDate: ${dueDate.toIso8601String()}'
        ')';
  }

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
