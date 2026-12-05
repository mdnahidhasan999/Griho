// noinspection SpellCheckingInspection
import 'billing_rule.dart';

enum MonthlyBillStatus { unpaid, partiallyPaid, paid, overdue, cancelled }

enum MonthlyBillType {
  rent,
  water,
  gas,
  garbage,
  serviceCharge,
  electricity,
  other,
}

class MonthlyBill {
  static const double _amountTolerance = 0.001;

  final String id;

  /// Firestore collection containing this bill.
  /// Rent records may come from monthlyRents.
  final String billCollection;
  final String ownerId;
  final String propertyId;
  final String floorId;
  final String unitId;
  final String tenantId;

  /// User account ID of the tenant.
  ///
  /// This can be null when the tenant profile exists
  /// but the tenant has not created/linked a user account yet.
  final String? tenantUserId;

  /// The billing rule used to create this monthly bill.
  ///
  /// For rent this refers to the rent rate.
  final String sourceRuleId;

  /// Type of this bill.
  final MonthlyBillType type;

  /// Whether this bill was generated from a fixed
  /// recurring rule or a variable monthly override.
  final BillingValueType valueType;
  final String? tenancyHistoryId;

  /// Immutable snapshot of custom title at the time of bill generation.
  final String? title;

  /// Immutable snapshot of the rule scope at the time of bill generation.
  final BillingScopeType? ruleScopeType;
  final String? ruleScopeId;

  /// Full immutable rule metadata snapshot so future rule edits never alter old bills.
  final Map<String, dynamic>? ruleSnapshot;

  /// Audit fields when a Variable bill overrides an existing Fixed bill.
  final String? overriddenFromRuleId;
  final double? overriddenFromAmount;

  /// Snapshot of the amount for this billing period.
  ///
  /// The amount is already known when the bill is generated.
  final double amount;

  /// Total amount already paid against this bill.
  final double paidAmount;

  /// Start of the billing period.
  final DateTime billingPeriodStart;

  /// End of the billing period.
  final DateTime billingPeriodEnd;

  /// Payment due date.
  final DateTime dueDate;

  final MonthlyBillStatus status;

  final DateTime createdAt;
  final DateTime updatedAt;

  const MonthlyBill({
    required this.id,
    this.billCollection = 'monthlyBills',
    required this.ownerId,
    required this.propertyId,
    required this.floorId,
    required this.unitId,
    required this.tenantId,
    this.tenantUserId,
    required this.sourceRuleId,
    required this.type,
    this.tenancyHistoryId,
    this.title,
    this.ruleScopeType,
    this.ruleScopeId,
    this.ruleSnapshot,
    this.overriddenFromRuleId,
    this.overriddenFromAmount,
    required this.valueType,
    required this.amount,
    required this.paidAmount,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.dueDate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Whether this bill was updated by a Variable override replacing a Fixed bill.
  bool get isOverriddenByVariable =>
      overriddenFromRuleId != null && overriddenFromRuleId!.trim().isNotEmpty;

  /// Remaining amount that the tenant still needs to pay.
  double get remainingAmount {
    final remaining = amount - paidAmount;

    if (!remaining.isFinite || remaining <= _amountTolerance) {
      return 0.0;
    }

    return remaining;
  }

  /// Whether the bill has passed its payment deadline as of [referenceDate]
  /// and still has an outstanding balance.
  bool isOverdueAt(DateTime referenceDate) {
    if (remainingAmount <= 0 ||
        status == MonthlyBillStatus.paid ||
        status == MonthlyBillStatus.cancelled) {
      return false;
    }

    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final deadline = DateTime(dueDate.year, dueDate.month, dueDate.day);

    return today.isAfter(deadline);
  }

  /// Whether the bill has passed its payment deadline
  /// and still has an outstanding balance.
  bool get isOverdue => isOverdueAt(DateTime.now());

  /// Returns the effective status without modifying
  /// the original Firestore status.
  MonthlyBillStatus get effectiveStatus {
    if (status == MonthlyBillStatus.paid ||
        status == MonthlyBillStatus.cancelled) {
      return status;
    }

    if (isOverdue) {
      return MonthlyBillStatus.overdue;
    }

    return status;
  }

  bool get isCancelled => status == MonthlyBillStatus.cancelled;

  bool get isFullyPaid =>
      status == MonthlyBillStatus.paid && remainingAmount == 0;

  bool get isPartiallyPaid {
    if (status == MonthlyBillStatus.paid ||
        status == MonthlyBillStatus.cancelled) {
      return false;
    }

    return status == MonthlyBillStatus.partiallyPaid ||
        (paidAmount > _amountTolerance && remainingAmount > 0);
  }

  bool get isUnpaid =>
      status == MonthlyBillStatus.unpaid && paidAmount <= _amountTolerance;

  MonthlyBill copyWith({
    String? id,
    String? billCollection,
    String? ownerId,
    String? propertyId,
    String? floorId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    bool clearTenantUserId = false,
    String? sourceRuleId,
    MonthlyBillType? type,
    String? tenancyHistoryId,
    bool clearTenancyHistoryId = false,
    String? title,
    bool clearTitle = false,
    BillingScopeType? ruleScopeType,
    bool clearRuleScopeType = false,
    String? ruleScopeId,
    bool clearRuleScopeId = false,
    Map<String, dynamic>? ruleSnapshot,
    bool clearRuleSnapshot = false,
    String? overriddenFromRuleId,
    bool clearOverriddenFromRuleId = false,
    double? overriddenFromAmount,
    bool clearOverriddenFromAmount = false,
    BillingValueType? valueType,
    double? amount,
    double? paidAmount,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
    MonthlyBillStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MonthlyBill(
      id: id ?? this.id,
      billCollection: billCollection ?? this.billCollection,
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      floorId: floorId ?? this.floorId,
      unitId: unitId ?? this.unitId,
      tenantId: tenantId ?? this.tenantId,
      tenantUserId: clearTenantUserId
          ? null
          : tenantUserId ?? this.tenantUserId,
      sourceRuleId: sourceRuleId ?? this.sourceRuleId,
      type: type ?? this.type,
      valueType: valueType ?? this.valueType,
      tenancyHistoryId: clearTenancyHistoryId
          ? null
          : tenancyHistoryId ?? this.tenancyHistoryId,
      title: clearTitle ? null : title ?? this.title,
      ruleScopeType: clearRuleScopeType
          ? null
          : ruleScopeType ?? this.ruleScopeType,
      ruleScopeId: clearRuleScopeId ? null : ruleScopeId ?? this.ruleScopeId,
      ruleSnapshot: clearRuleSnapshot
          ? null
          : ruleSnapshot ?? this.ruleSnapshot,
      overriddenFromRuleId: clearOverriddenFromRuleId
          ? null
          : overriddenFromRuleId ?? this.overriddenFromRuleId,
      overriddenFromAmount: clearOverriddenFromAmount
          ? null
          : overriddenFromAmount ?? this.overriddenFromAmount,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is MonthlyBill &&
        other.id == id &&
        other.billCollection == billCollection &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.floorId == floorId &&
        other.unitId == unitId &&
        other.tenantId == tenantId &&
        other.tenantUserId == tenantUserId &&
        other.sourceRuleId == sourceRuleId &&
        other.type == type &&
        other.valueType == valueType &&
        other.tenancyHistoryId == tenancyHistoryId &&
        other.title == title &&
        other.ruleScopeType == ruleScopeType &&
        other.ruleScopeId == ruleScopeId &&
        _deepEquals(other.ruleSnapshot, ruleSnapshot) &&
        other.overriddenFromRuleId == overriddenFromRuleId &&
        other.overriddenFromAmount == overriddenFromAmount &&
        other.amount == amount &&
        other.paidAmount == paidAmount &&
        other.billingPeriodStart == billingPeriodStart &&
        other.billingPeriodEnd == billingPeriodEnd &&
        other.dueDate == dueDate &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    billCollection,
    ownerId,
    propertyId,
    floorId,
    unitId,
    tenantId,
    tenantUserId,
    sourceRuleId,
    type,
    valueType,
    tenancyHistoryId,
    title,
    ruleScopeType,
    ruleScopeId,
    _deepHash(ruleSnapshot),
    overriddenFromRuleId,
    overriddenFromAmount,
    amount,
    paidAmount,
    billingPeriodStart,
    billingPeriodEnd,
    dueDate,
    status,
    createdAt,
    updatedAt,
  ]);

  @override
  String toString() {
    return 'MonthlyBill('
        'id: $id, '
        'collection: $billCollection, '
        'propertyId: $propertyId, '
        'unitId: $unitId, '
        'tenantId: $tenantId, '
        'type: ${type.name}, '
        'valueType: ${valueType.name}, '
        'amount: $amount, '
        'paidAmount: $paidAmount, '
        'status: ${status.name}, '
        'billingPeriodStart: ${billingPeriodStart.toIso8601String()}'
        ')';
  }

  static bool _deepEquals(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final entry in a.entries) {
        if (!b.containsKey(entry.key) ||
            !_deepEquals(entry.value, b[entry.key])) {
          return false;
        }
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  static int _deepHash(Object? value) {
    if (value is Map) {
      return Object.hashAllUnordered(
        value.entries.map((e) => Object.hash(e.key, _deepHash(e.value))),
      );
    }
    if (value is List) {
      return Object.hashAll(value.map(_deepHash));
    }
    return value.hashCode;
  }
}
