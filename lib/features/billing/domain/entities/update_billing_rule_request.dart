// noinspection SpellCheckingInspection
import 'billing_rule.dart';

class UpdateBillingRuleRequest {
  final String ruleId;
  final String ownerId;

  final BillingChargeType chargeType;
  final BillingValueType valueType;

  final double amount;

  final String? title;

  final DateTime effectiveFrom;
  final DateTime? effectiveTo;

  final bool isActive;

  const UpdateBillingRuleRequest({
    required this.ruleId,
    required this.ownerId,
    required this.chargeType,
    required this.valueType,
    required this.amount,
    this.title,
    required this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
  });

  UpdateBillingRuleRequest copyWith({
    String? ruleId,
    String? ownerId,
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
    return UpdateBillingRuleRequest(
      ruleId: ruleId ?? this.ruleId,
      ownerId: ownerId ?? this.ownerId,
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

    return other is UpdateBillingRuleRequest &&
        other.ruleId == ruleId &&
        other.ownerId == ownerId &&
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
    ruleId,
    ownerId,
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
    return 'UpdateBillingRuleRequest('
        'ruleId: $ruleId, '
        'ownerId: $ownerId, '
        'chargeType: ${chargeType.name}, '
        'valueType: ${valueType.name}, '
        'amount: $amount, '
        'effectiveFrom: ${effectiveFrom.toIso8601String()}, '
        'effectiveTo: ${effectiveTo?.toIso8601String()}, '
        'isActive: $isActive'
        ')';
  }
}
