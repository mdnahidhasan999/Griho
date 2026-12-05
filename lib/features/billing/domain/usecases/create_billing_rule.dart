// noinspection SpellCheckingInspection
import '../entities/billing_rule.dart';
import '../entities/create_billing_rule_request.dart';
import '../repositories/billing_rule_repository.dart';

class CreateBillingRule {
  final BillingRuleRepository _repository;

  const CreateBillingRule({required this._repository});

  Future<BillingRule> call(CreateBillingRuleRequest request) async {
    final ownerId = request.ownerId.trim();
    final propertyId = request.propertyId.trim();
    final scopeId = request.scopeId.trim();
    final rawTitle = request.title?.trim();
    final normalizedTitle = (rawTitle == null || rawTitle.isEmpty)
        ? null
        : rawTitle;

    // =========================================================================
    // BASIC VALIDATION
    // =========================================================================

    if (ownerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (propertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (scopeId.isEmpty) {
      throw ArgumentError('Billing scope ID cannot be empty.');
    }

    // =========================================================================
    // OTHER CHARGE TITLE
    // =========================================================================

    if (request.chargeType == BillingChargeType.other &&
        normalizedTitle == null) {
      throw ArgumentError('A title is required for the Other billing type.');
    }

    // =========================================================================
    // FIXED / VARIABLE AMOUNT VALIDATION
    // =========================================================================

    if (!request.amount.isFinite || request.amount < 0) {
      throw ArgumentError(
        'Billing amount must be a valid number that is zero or greater.',
      );
    }

    // Variable বিল নির্দিষ্ট একটি মাসের জন্য হওয়ায় এর শেষ মেয়াদ (effectiveTo) থাকা আবশ্যক
    if (request.valueType == BillingValueType.variable &&
        request.effectiveTo == null) {
      throw ArgumentError(
        'Variable billing rules must have an end date (effectiveTo).',
      );
    }

    // =========================================================================
    // DATE VALIDATION
    // =========================================================================

    final normalizedEffectiveFrom = _normalizeMonthStart(request.effectiveFrom);
    final normalizedEffectiveTo = request.effectiveTo == null
        ? null
        : _normalizeMonthStart(request.effectiveTo!);

    if (normalizedEffectiveTo != null &&
        !normalizedEffectiveTo.isAfter(normalizedEffectiveFrom)) {
      throw ArgumentError(
        'Effective end date must be after the effective start date.',
      );
    }

    final normalizedRequest = request.copyWith(
      ownerId: ownerId,
      propertyId: propertyId,
      scopeId: scopeId,
      title: normalizedTitle,
      clearTitle: normalizedTitle == null,
      effectiveFrom: normalizedEffectiveFrom,
      effectiveTo: normalizedEffectiveTo,
      clearEffectiveTo: normalizedEffectiveTo == null,
    );

    return _repository.createBillingRule(normalizedRequest);
  }

  DateTime _normalizeMonthStart(DateTime date) =>
      DateTime(date.year, date.month, 1);
}
