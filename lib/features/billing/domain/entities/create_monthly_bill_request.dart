// noinspection SpellCheckingInspection
import 'billing_rule.dart';
import 'monthly_bill.dart';

class CreateMonthlyBillRequest {
  final String ownerId;
  final String propertyId;
  final String floorId;
  final String unitId;
  final String tenantId;
  final String? tenantUserId;
  final String? tenancyHistoryId;

  final String sourceRuleId;

  /// Optional immutable rule metadata captured at bill generation time.
  final String? title;
  final BillingScopeType? ruleScopeType;
  final String? ruleScopeId;
  final Map<String, dynamic>? ruleSnapshot;

  final MonthlyBillType type;
  final BillingValueType valueType;

  final double amount;

  final DateTime billingPeriodStart;
  final DateTime billingPeriodEnd;
  final DateTime dueDate;

  final MonthlyBillStatus status;

  const CreateMonthlyBillRequest({
    required this.ownerId,
    required this.propertyId,
    required this.floorId,
    required this.unitId,
    required this.tenantId,
    this.tenantUserId,
    this.tenancyHistoryId,
    required this.sourceRuleId,
    this.title,
    this.ruleScopeType,
    this.ruleScopeId,
    this.ruleSnapshot,
    required this.type,
    required this.valueType,
    required this.amount,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.dueDate,
    this.status = MonthlyBillStatus.unpaid,
  });

  CreateMonthlyBillRequest copyWith({
    String? ownerId,
    String? propertyId,
    String? floorId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    bool clearTenantUserId = false,
    String? tenancyHistoryId,
    bool clearTenancyHistoryId = false,
    String? sourceRuleId,
    String? title,
    bool clearTitle = false,
    BillingScopeType? ruleScopeType,
    bool clearRuleScopeType = false,
    String? ruleScopeId,
    bool clearRuleScopeId = false,
    Map<String, dynamic>? ruleSnapshot,
    bool clearRuleSnapshot = false,
    MonthlyBillType? type,
    BillingValueType? valueType,
    double? amount,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
    MonthlyBillStatus? status,
  }) {
    return CreateMonthlyBillRequest(
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      floorId: floorId ?? this.floorId,
      unitId: unitId ?? this.unitId,
      tenantId: tenantId ?? this.tenantId,
      tenantUserId: clearTenantUserId
          ? null
          : tenantUserId ?? this.tenantUserId,
      tenancyHistoryId: clearTenancyHistoryId
          ? null
          : tenancyHistoryId ?? this.tenancyHistoryId,
      sourceRuleId: sourceRuleId ?? this.sourceRuleId,
      title: clearTitle ? null : title ?? this.title,
      ruleScopeType: clearRuleScopeType
          ? null
          : ruleScopeType ?? this.ruleScopeType,
      ruleScopeId: clearRuleScopeId ? null : ruleScopeId ?? this.ruleScopeId,
      ruleSnapshot: clearRuleSnapshot
          ? null
          : ruleSnapshot ?? this.ruleSnapshot,
      type: type ?? this.type,
      valueType: valueType ?? this.valueType,
      amount: amount ?? this.amount,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is CreateMonthlyBillRequest &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.floorId == floorId &&
        other.unitId == unitId &&
        other.tenantId == tenantId &&
        other.tenantUserId == tenantUserId &&
        other.tenancyHistoryId == tenancyHistoryId &&
        other.sourceRuleId == sourceRuleId &&
        other.title == title &&
        other.ruleScopeType == ruleScopeType &&
        other.ruleScopeId == ruleScopeId &&
        _deepEquals(other.ruleSnapshot, ruleSnapshot) &&
        other.type == type &&
        other.valueType == valueType &&
        other.amount == amount &&
        other.billingPeriodStart == billingPeriodStart &&
        other.billingPeriodEnd == billingPeriodEnd &&
        other.dueDate == dueDate &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hashAll([
    ownerId,
    propertyId,
    floorId,
    unitId,
    tenantId,
    tenantUserId,
    tenancyHistoryId,
    sourceRuleId,
    title,
    ruleScopeType,
    ruleScopeId,
    _deepHash(ruleSnapshot),
    type,
    valueType,
    amount,
    billingPeriodStart,
    billingPeriodEnd,
    dueDate,
    status,
  ]);

  @override
  String toString() {
    return 'CreateMonthlyBillRequest('
        'ownerId: $ownerId, '
        'propertyId: $propertyId, '
        'unitId: $unitId, '
        'tenantId: $tenantId, '
        'type: ${type.name}, '
        'valueType: ${valueType.name}, '
        'amount: $amount, '
        'billingPeriodStart: ${billingPeriodStart.toIso8601String()}, '
        'dueDate: ${dueDate.toIso8601String()}, '
        'status: ${status.name}'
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
