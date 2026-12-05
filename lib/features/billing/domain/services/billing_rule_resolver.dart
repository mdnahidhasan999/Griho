// noinspection SpellCheckingInspection
import '../entities/billing_rule.dart';
import '../entities/resolved_billing_rule.dart';

class BillingRuleResolver {
  const BillingRuleResolver();

  ResolvedBillingRule? resolve({
    required List<BillingRule> rules,
    required String propertyId,
    String? floorId,
    String? unitId,
    String? tenantId,
    required BillingChargeType chargeType,

    /// The billing period date for which the billing rule must be resolved.
    required DateTime effectiveAt,

    /// Whether closed historical fixed rules (`isActive == false` with a
    /// bounded `effectiveTo`) remain eligible for months prior to `effectiveTo`.
    ///
    /// Matches [BillingRuleDataSource.getBillingRulesForPeriod] so scheduling
    /// a future fixed rule never breaks billing for the current or prior months.
    bool includeSupersededFixed = true,
  }) {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final normalizedFloorId = _normalizeId(floorId);
    final normalizedUnitId = _normalizeId(unitId);
    final normalizedTenantId = _normalizeId(tenantId);

    final matchingRules = rules.where((rule) {
      if (rule.propertyId.trim() != normalizedPropertyId) {
        return false;
      }

      if (rule.chargeType != chargeType) {
        return false;
      }

      // Excludes manually deactivated rules and expired Variable rules,
      // allowing Fixed rules (including superseded historical ranges) to apply
      // cleanly for their valid billing months.
      if (!rule.isEffectiveForMonth(
        effectiveAt,
        includeSupersededFixed: includeSupersededFixed,
      )) {
        return false;
      }

      return _matchesScope(
        rule: rule,
        propertyId: normalizedPropertyId,
        floorId: normalizedFloorId,
        unitId: normalizedUnitId,
        tenantId: normalizedTenantId,
      );
    }).toList();

    if (matchingRules.isEmpty) {
      return null;
    }

    matchingRules.sort(compareRulesByPriority);

    final selectedRule = matchingRules.first;

    return ResolvedBillingRule(rule: selectedRule, amount: selectedRule.amount);
  }

  /// Deterministic priority comparator shared across rule resolution:
  /// 1. Variable rules override Fixed rules for the target month.
  /// 2. More specific scopes (tenant > unit > floor > property) win.
  /// 3. Newer [effectiveFrom] month wins.
  /// 4. More recently updated rule wins.
  /// 5. Lexicographically smaller rule ID breaks any remaining tie.
  static int compareRulesByPriority(BillingRule a, BillingRule b) {
    final valueTypeComparison = _valueTypePriority(
      b.valueType,
    ).compareTo(_valueTypePriority(a.valueType));

    if (valueTypeComparison != 0) {
      return valueTypeComparison;
    }

    final priorityComparison = _scopePriority(
      b.scopeType,
    ).compareTo(_scopePriority(a.scopeType));

    if (priorityComparison != 0) {
      return priorityComparison;
    }

    final effectiveFromComparison = _normalizeMonthStart(
      b.effectiveFrom,
    ).compareTo(_normalizeMonthStart(a.effectiveFrom));

    if (effectiveFromComparison != 0) {
      return effectiveFromComparison;
    }

    final updatedAtComparison = b.updatedAt.compareTo(a.updatedAt);

    if (updatedAtComparison != 0) {
      return updatedAtComparison;
    }

    return a.id.compareTo(b.id);
  }

  // ==========================================================================
  // SCOPE MATCHING
  // ==========================================================================

  bool _matchesScope({
    required BillingRule rule,
    required String propertyId,
    required String? floorId,
    required String? unitId,
    required String? tenantId,
  }) {
    final normalizedScopeId = rule.scopeId.trim();

    return switch (rule.scopeType) {
      BillingScopeType.property =>
        normalizedScopeId.isEmpty || normalizedScopeId == propertyId,
      BillingScopeType.floor => _matchesId(normalizedScopeId, floorId),
      BillingScopeType.unit => _matchesId(normalizedScopeId, unitId),
      BillingScopeType.tenant => _matchesId(normalizedScopeId, tenantId),
    };
  }

  bool _matchesId(String normalizedRuleScopeId, String? normalizedTargetId) {
    if (normalizedTargetId == null || normalizedRuleScopeId.isEmpty) {
      return false;
    }

    return normalizedRuleScopeId == normalizedTargetId;
  }

  // ==========================================================================
  // PRIORITY & NORMALIZATION
  // ==========================================================================

  static int _scopePriority(BillingScopeType scopeType) => switch (scopeType) {
    BillingScopeType.property => 1,
    BillingScopeType.floor => 2,
    BillingScopeType.unit => 3,
    BillingScopeType.tenant => 4,
  };

  static int _valueTypePriority(BillingValueType valueType) =>
      switch (valueType) {
        BillingValueType.fixed => 1,
        BillingValueType.variable => 2,
      };

  static DateTime _normalizeMonthStart(DateTime date) =>
      DateTime(date.year, date.month, 1);

  String? _normalizeId(String? value) {
    if (value == null) {
      return null;
    }

    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }
}
