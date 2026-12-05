// noinspection SpellCheckingInspection
import 'billing_rule.dart';

class ResolvedBillingRule {
  final BillingRule rule;

  /// The amount configured by the selected rule.
  ///
  /// For fixed billing this contains the configured amount.
  /// For variable billing this may be null until the
  /// actual monthly amount is entered.
  final double? amount;

  const ResolvedBillingRule({required this.rule, required this.amount});

  bool get isFixed => rule.valueType == BillingValueType.fixed;

  bool get isVariable => rule.valueType == BillingValueType.variable;

  bool get hasAmount => amount != null && amount!.isFinite && amount! >= 0;

  ResolvedBillingRule copyWith({
    BillingRule? rule,
    double? amount,
    bool clearAmount = false,
  }) {
    return ResolvedBillingRule(
      rule: rule ?? this.rule,
      amount: clearAmount ? null : amount ?? this.amount,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is ResolvedBillingRule &&
        other.rule == rule &&
        other.amount == amount;
  }

  @override
  int get hashCode => Object.hash(rule, amount);

  @override
  String toString() {
    return 'ResolvedBillingRule('
        'ruleId: ${rule.id}, '
        'chargeType: ${rule.chargeType.name}, '
        'valueType: ${rule.valueType.name}, '
        'amount: $amount'
        ')';
  }
}
