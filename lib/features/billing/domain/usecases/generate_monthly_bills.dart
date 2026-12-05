// noinspection SpellCheckingInspection
import '../entities/billing_rule.dart';
import '../entities/create_monthly_bill_request.dart';
import '../entities/monthly_bill.dart';
import '../repositories/billing_rule_repository.dart';
import '../repositories/monthly_bill_repository.dart';
import '../services/billing_rule_resolver.dart';

class GenerateMonthlyBills {
  final BillingRuleRepository _billingRuleRepository;
  final MonthlyBillRepository _monthlyBillRepository;
  final BillingRuleResolver _ruleResolver;

  const GenerateMonthlyBills({
    required this._billingRuleRepository,
    required this._monthlyBillRepository,
    this._ruleResolver = const BillingRuleResolver(),
  });

  Future<List<MonthlyBill>> call({
    required String ownerId,
    required String propertyId,
    required List<MonthlyBillTarget> targets,
    required DateTime billingPeriodStart,
    required DateTime billingPeriodEnd,
    required DateTime dueDate,
    BillingValueType? onlyValueType,
  }) async {
    final normalizedOwnerId = ownerId.trim();
    final normalizedPropertyId = propertyId.trim();

    // =========================================================================
    // VALIDATION
    // =========================================================================

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final normalizedPeriodStart = _normalizeMonthStart(billingPeriodStart);
    final normalizedPeriodEnd = _normalizeMonthStart(billingPeriodEnd);

    if (!normalizedPeriodEnd.isAfter(normalizedPeriodStart)) {
      throw ArgumentError(
        'Billing period end must be after billing period start.',
      );
    }

    final normalizedDueDate = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
    );

    if (normalizedDueDate.isBefore(normalizedPeriodStart)) {
      throw ArgumentError('Due date cannot be before billing period start.');
    }

    if (targets.isEmpty) {
      return const [];
    }

    // =========================================================================
    // 1. LOAD BILLING RULES FOR PERIOD
    // =========================================================================

    final rules = await _billingRuleRepository.getBillingRulesForPeriod(
      ownerId: normalizedOwnerId,
      propertyId: normalizedPropertyId,
      date: normalizedPeriodStart,
    );

    if (rules.isEmpty) {
      return const [];
    }

    // =========================================================================
    // 2. SINGLE BATCH READ FOR DUPLICATE & OVERRIDE CHECK
    // =========================================================================

    final existingPeriodBills = await _monthlyBillRepository
        .getMonthlyBillsByPropertyAndPeriod(
          ownerId: normalizedOwnerId,
          propertyId: normalizedPropertyId,
          billingPeriodStart: normalizedPeriodStart,
        );

    final existingBillsByKey = <String, MonthlyBill>{
      for (final bill in existingPeriodBills)
        _buildBillKey(
          unitId: bill.unitId,
          tenantId: bill.tenantId,
          type: bill.type,
        ): bill,
    };

    // =========================================================================
    // 3. GENERATE MISSING BILLS OR APPLY VARIABLE OVERRIDES OVER FIXED BILLS
    // =========================================================================

    final generatedBills = <MonthlyBill>[];

    for (final target in targets) {
      final normalizedTarget = target.normalized();

      if (normalizedTarget == null) {
        continue;
      }

      for (final chargeType in BillingChargeType.values) {
        final resolved = _ruleResolver.resolve(
          rules: rules,
          propertyId: normalizedPropertyId,
          floorId: normalizedTarget.floorId,
          unitId: normalizedTarget.unitId,
          tenantId: normalizedTarget.tenantId,
          chargeType: chargeType,
          effectiveAt: normalizedPeriodStart,
        );

        if (resolved == null) {
          continue;
        }

        final rule = resolved.rule;

        if (onlyValueType != null && rule.valueType != onlyValueType) {
          continue;
        }

        if (!rule.amount.isFinite || rule.amount < 0) {
          continue;
        }

        final billType = _toMonthlyBillType(rule.chargeType);

        if (billType == MonthlyBillType.rent) {
          continue;
        }

        final candidateKey = _buildBillKey(
          unitId: normalizedTarget.unitId,
          tenantId: normalizedTarget.tenantId,
          type: billType,
        );

        final existingBill = existingBillsByKey[candidateKey];

        if (existingBill != null) {
          final canOverrideFixedBill =
              existingBill.status != MonthlyBillStatus.cancelled &&
              existingBill.valueType == BillingValueType.fixed &&
              rule.valueType == BillingValueType.variable &&
              rule.amount >= existingBill.paidAmount;

          final isReplacingCancelledBill =
              existingBill.status == MonthlyBillStatus.cancelled;

          if (!canOverrideFixedBill && !isReplacingCancelledBill) {
            continue;
          }
        }

        final request = CreateMonthlyBillRequest(
          ownerId: normalizedOwnerId,
          propertyId: normalizedPropertyId,
          floorId: normalizedTarget.floorId,
          unitId: normalizedTarget.unitId,
          tenantId: normalizedTarget.tenantId,
          tenantUserId: normalizedTarget.tenantUserId,
          tenancyHistoryId: normalizedTarget.tenancyHistoryId,
          sourceRuleId: rule.id,
          title: rule.title,
          ruleScopeType: rule.scopeType,
          ruleScopeId: rule.scopeId,
          ruleSnapshot: rule.toImmutableSnapshot(),
          type: billType,
          valueType: rule.valueType,
          amount: rule.amount,
          billingPeriodStart: normalizedPeriodStart,
          billingPeriodEnd: normalizedPeriodEnd,
          dueDate: normalizedDueDate,
          status: MonthlyBillStatus.unpaid,
        );

        try {
          final bill = await _monthlyBillRepository.createMonthlyBill(
            request: request,
          );

          existingBillsByKey[candidateKey] = bill;
          generatedBills.add(bill);
        } on StateError catch (error) {
          if (!_isDuplicateBillError(error)) {
            rethrow;
          }
        }
      }
    }

    return generatedBills;
  }

  DateTime _normalizeMonthStart(DateTime date) =>
      DateTime(date.year, date.month, 1);

  String _buildBillKey({
    required String unitId,
    required String tenantId,
    required MonthlyBillType type,
  }) {
    return '${unitId.trim()}_${tenantId.trim()}_${type.name}';
  }

  MonthlyBillType _toMonthlyBillType(BillingChargeType type) => switch (type) {
    BillingChargeType.water => MonthlyBillType.water,
    BillingChargeType.gas => MonthlyBillType.gas,
    BillingChargeType.garbage => MonthlyBillType.garbage,
    BillingChargeType.serviceCharge => MonthlyBillType.serviceCharge,
    BillingChargeType.electricity => MonthlyBillType.electricity,
    BillingChargeType.other => MonthlyBillType.other,
  };

  bool _isDuplicateBillError(StateError error) {
    return error.message.toString().contains(
      'Monthly bill already exists for this '
      'tenant, bill type and billing period.',
    );
  }
}

class MonthlyBillTarget {
  final String floorId;
  final String unitId;
  final String tenantId;
  final String? tenantUserId;
  final String? tenancyHistoryId;

  const MonthlyBillTarget({
    required this.floorId,
    required this.unitId,
    required this.tenantId,
    this.tenantUserId,
    this.tenancyHistoryId,
  });

  MonthlyBillTarget? normalized() {
    final normalizedFloorId = floorId.trim();
    final normalizedUnitId = unitId.trim();
    final normalizedTenantId = tenantId.trim();

    if (normalizedFloorId.isEmpty ||
        normalizedUnitId.isEmpty ||
        normalizedTenantId.isEmpty) {
      return null;
    }

    final normalizedTenantUserId = tenantUserId?.trim();
    final normalizedTenancyHistoryId = tenancyHistoryId?.trim();

    return MonthlyBillTarget(
      floorId: normalizedFloorId,
      unitId: normalizedUnitId,
      tenantId: normalizedTenantId,
      tenantUserId:
          normalizedTenantUserId == null || normalizedTenantUserId.isEmpty
          ? null
          : normalizedTenantUserId,
      tenancyHistoryId:
          normalizedTenancyHistoryId == null ||
              normalizedTenancyHistoryId.isEmpty
          ? null
          : normalizedTenancyHistoryId,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is MonthlyBillTarget &&
        other.floorId == floorId &&
        other.unitId == unitId &&
        other.tenantId == tenantId &&
        other.tenantUserId == tenantUserId &&
        other.tenancyHistoryId == tenancyHistoryId;
  }

  @override
  int get hashCode =>
      Object.hash(floorId, unitId, tenantId, tenantUserId, tenancyHistoryId);

  @override
  String toString() {
    return 'MonthlyBillTarget('
        'floorId: $floorId, '
        'unitId: $unitId, '
        'tenantId: $tenantId, '
        'tenantUserId: $tenantUserId, '
        'tenancyHistoryId: $tenancyHistoryId'
        ')';
  }
}
