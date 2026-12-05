// noinspection SpellCheckingInspection
import 'billing_rule.dart';

class CreateBillingRuleRequest {
  final String ownerId;
  final String propertyId;

  final BillingScopeType scopeType;
  final String scopeId;

  final BillingChargeType chargeType;
  final BillingValueType valueType;

  final double amount;

  final String? title;

  final DateTime effectiveFrom;
  final DateTime? effectiveTo;

  final bool isActive;

  const CreateBillingRuleRequest({
    required this.ownerId,
    required this.propertyId,
    required this.scopeType,
    required this.scopeId,
    required this.chargeType,
    required this.valueType,
    required this.amount,
    this.title,
    required this.effectiveFrom,
    this.effectiveTo,
    this.isActive = true,
  });

  CreateBillingRuleRequest copyWith({
    String? ownerId,
    String? propertyId,
    BillingScopeType? scopeType,
    String? scopeId,
    BillingChargeType? chargeType,
    BillingValueType? valueType,
    double? amount,
    String? title,
    DateTime? effectiveFrom,
    DateTime? effectiveTo,
    bool? isActive,
    bool clearTitle = false,
    bool clearEffectiveTo = false,
  }) {
    return CreateBillingRuleRequest(
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      scopeType: scopeType ?? this.scopeType,
      scopeId: scopeId ?? this.scopeId,
      chargeType: chargeType ?? this.chargeType,
      valueType: valueType ?? this.valueType,
      amount: amount ?? this.amount,
      title: clearTitle ? null : title ?? this.title,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveTo: clearEffectiveTo ? null : effectiveTo ?? this.effectiveTo,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is CreateBillingRuleRequest &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.scopeType == scopeType &&
        other.scopeId == scopeId &&
        other.chargeType == chargeType &&
        other.valueType == valueType &&
        other.amount == amount &&
        other.title == title &&
        other.effectiveFrom == effectiveFrom &&
        other.effectiveTo == effectiveTo &&
        other.isActive == isActive;
  }

  @override
  int get hashCode => Object.hash(
    ownerId,
    propertyId,
    scopeType,
    scopeId,
    chargeType,
    valueType,
    amount,
    title,
    effectiveFrom,
    effectiveTo,
    isActive,
  );

  @override
  String toString() {
    return 'CreateBillingRuleRequest('
        'ownerId: $ownerId, '
        'propertyId: $propertyId, '
        'scopeType: ${scopeType.name}, '
        'scopeId: $scopeId, '
        'chargeType: ${chargeType.name}, '
        'valueType: ${valueType.name}, '
        'amount: $amount, '
        'effectiveFrom: ${effectiveFrom.toIso8601String()}, '
        'effectiveTo: ${effectiveTo?.toIso8601String()}, '
        'isActive: $isActive'
        ')';
  }
}
