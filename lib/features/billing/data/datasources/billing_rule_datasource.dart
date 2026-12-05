// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/billing_rule.dart';
import '../../domain/entities/create_billing_rule_request.dart';
import '../../domain/entities/update_billing_rule_request.dart';
import '../models/billing_rule_model.dart';

typedef JsonMap = Map<String, dynamic>;

class BillingRuleDataSource {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  BillingRuleDataSource({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  static const String _collectionName = 'billingRules';
  static const String _managerAccessCollection = 'managerAccess';

  CollectionReference<JsonMap> get _collection =>
      _firestore.collection(_collectionName);

  CollectionReference<JsonMap> get _managerAccess =>
      _firestore.collection(_managerAccessCollection);

  Future<bool> _canManagePropertyRules({
    required String propertyOwnerId,
    required String propertyId,
  }) async {
    final currentUid = _auth.currentUser?.uid.trim() ?? '';
    if (currentUid.isEmpty) {
      return false;
    }

    if (currentUid == propertyOwnerId) {
      return true;
    }

    final accessDoc = await _managerAccess
        .doc('${currentUid}_$propertyId')
        .get();
    final status = (accessDoc.data()?['status'] as String?)
        ?.trim()
        .toLowerCase();

    return accessDoc.exists && status == 'active';
  }

  // ===========================================================================
  // CREATE
  // ===========================================================================

  Future<BillingRuleModel> createBillingRule({
    required CreateBillingRuleRequest request,
  }) async {
    final ownerId = request.ownerId.trim();
    final propertyId = request.propertyId.trim();
    final scopeId = request.scopeId.trim();

    _validateRequiredId(ownerId, 'Owner ID');
    _validateRequiredId(propertyId, 'Property ID');
    _validateRequiredId(scopeId, 'Billing scope ID');

    final allowed = await _canManagePropertyRules(
      propertyOwnerId: ownerId,
      propertyId: propertyId,
    );
    if (!allowed) {
      throw StateError('You are not allowed to create this billing rule.');
    }

    _validateAmount(valueType: request.valueType, amount: request.amount);
    _validateTitle(chargeType: request.chargeType, title: request.title);

    final effectiveFrom = _normalizeMonthStart(request.effectiveFrom);

    final effectiveTo = request.valueType == BillingValueType.variable
        ? _nextMonthStart(effectiveFrom)
        : request.effectiveTo == null
        ? null
        : _normalizeMonthStart(request.effectiveTo!);

    _validateEffectiveDates(
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
    );

    final relatedRulesSnapshot = await _getRelatedRules(
      ownerId: ownerId,
      propertyId: propertyId,
      scopeType: request.scopeType,
      scopeId: scopeId,
      chargeType: request.chargeType,
    );

    final relatedRules = relatedRulesSnapshot.docs
        .map(BillingRuleModel.fromFirestore)
        .toList();

    _validateNewRuleVersion(
      rules: relatedRules,
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      valueType: request.valueType,
    );

    final previousFixedRule = request.valueType == BillingValueType.fixed
        ? _findPreviousRule(
            rules: relatedRules,
            effectiveFrom: effectiveFrom,
            valueType: BillingValueType.fixed,
          )
        : null;

    final nextFixedRule = request.valueType == BillingValueType.fixed
        ? _findNextRule(
            rules: relatedRules,
            effectiveFrom: effectiveFrom,
            valueType: BillingValueType.fixed,
          )
        : null;

    final now = DateTime.now();
    final newDocument = _collection.doc();

    final newRule = BillingRuleModel(
      id: newDocument.id,
      ownerId: ownerId,
      propertyId: propertyId,
      scopeType: request.scopeType,
      scopeId: scopeId,
      chargeType: request.chargeType,
      valueType: request.valueType,
      amount: request.amount,
      title: _normalizeNullableString(request.title),
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      isActive: request.isActive,
      createdAt: now,
      updatedAt: now,
    );

    await _firestore.runTransaction((transaction) async {
      DocumentSnapshot<JsonMap>? previousSnapshot;

      if (previousFixedRule != null &&
          _shouldClosePreviousRule(previousFixedRule, effectiveFrom)) {
        previousSnapshot = await transaction.get(
          _collection.doc(previousFixedRule.id),
        );

        if (!previousSnapshot.exists) {
          throw StateError('The previous billing rule no longer exists.');
        }

        final currentPreviousRule = BillingRuleModel.fromFirestore(
          previousSnapshot,
        );

        _validatePreviousRuleStillMatches(
          currentPreviousRule,
          previousFixedRule,
          effectiveFrom,
        );
      }

      if (nextFixedRule != null) {
        final nextSnapshot = await transaction.get(
          _collection.doc(nextFixedRule.id),
        );

        if (!nextSnapshot.exists) {
          throw StateError('The future billing rule no longer exists.');
        }

        final currentNextRule = BillingRuleModel.fromFirestore(nextSnapshot);

        if (!_ruleEffectiveFrom(
          currentNextRule,
        ).isAtSameMomentAs(_ruleEffectiveFrom(nextFixedRule))) {
          throw StateError(
            'The future billing rule changed while the operation was being processed.',
          );
        }
      }

      if (previousSnapshot != null && previousFixedRule != null) {
        transaction.update(_collection.doc(previousFixedRule.id), {
          'effectiveTo': Timestamp.fromDate(effectiveFrom),
          'isActive': false,
          'updatedAt': Timestamp.fromDate(now),
        });
      }

      transaction.set(newDocument, newRule.toFirestore());
    });

    return newRule;
  }

  // ===========================================================================
  // GET
  // ===========================================================================

  Future<BillingRuleModel?> getBillingRuleById(String ruleId) async {
    final normalizedId = ruleId.trim();
    if (normalizedId.isEmpty) {
      return null;
    }

    final document = await _collection.doc(normalizedId).get();
    if (!document.exists) {
      return null;
    }

    return BillingRuleModel.fromFirestore(document);
  }

  Future<List<BillingRuleModel>> getPropertyBillingRules({
    required String ownerId,
    required String propertyId,
  }) async {
    final normalizedOwnerId = ownerId.trim();
    final normalizedPropertyId = propertyId.trim();

    _validateRequiredId(normalizedOwnerId, 'Owner ID');
    _validateRequiredId(normalizedPropertyId, 'Property ID');

    final snapshot = await _collection
        .where('ownerId', isEqualTo: normalizedOwnerId)
        .where('propertyId', isEqualTo: normalizedPropertyId)
        .limit(250)
        .get();

    final rules = snapshot.docs.map(BillingRuleModel.fromFirestore).toList();
    rules.sort((a, b) {
      final effectiveCompare = b.effectiveFrom.compareTo(a.effectiveFrom);
      if (effectiveCompare != 0) return effectiveCompare;
      final updatedCompare = b.updatedAt.compareTo(a.updatedAt);
      if (updatedCompare != 0) return updatedCompare;
      return a.id.compareTo(b.id);
    });
    return rules;
  }

  Future<List<BillingRuleModel>> getBillingRulesForPeriod({
    required String ownerId,
    required String propertyId,
    required DateTime date,
  }) async {
    final periodStart = _normalizeMonthStart(date);

    final rules = await getPropertyBillingRules(
      ownerId: ownerId,
      propertyId: propertyId,
    );

    return rules.where((rule) {
      final ruleStart = _ruleEffectiveFrom(rule);
      final ruleEnd = _ruleEffectiveTo(rule);

      if (periodStart.isBefore(ruleStart)) {
        return false;
      }

      if (ruleEnd != null && !periodStart.isBefore(ruleEnd)) {
        return false;
      }

      if (!rule.isActive && rule.valueType == BillingValueType.variable) {
        return false;
      }

      if (!rule.isActive &&
          rule.valueType == BillingValueType.fixed &&
          ruleEnd == null) {
        return false;
      }

      return true;
    }).toList();
  }

  // ===========================================================================
  // UPDATE (OWNER OR ACTIVE MANAGER)
  // ===========================================================================

  Future<BillingRuleModel> updateBillingRule({
    required UpdateBillingRuleRequest request,
  }) async {
    final ruleId = request.ruleId.trim();
    final passedOwnerId = request.ownerId.trim();

    _validateRequiredId(ruleId, 'Billing rule ID');
    _validateRequiredId(passedOwnerId, 'Owner ID');

    final existingDocument = _collection.doc(ruleId);
    final existingSnapshot = await existingDocument.get();

    if (!existingSnapshot.exists) {
      throw StateError('Billing rule not found.');
    }

    final existingRule = BillingRuleModel.fromFirestore(existingSnapshot);
    final trueOwnerId = existingRule.ownerId;

    final allowed = await _canManagePropertyRules(
      propertyOwnerId: trueOwnerId,
      propertyId: existingRule.propertyId,
    );

    if (!allowed) {
      throw StateError('You are not allowed to update this billing rule.');
    }

    if (request.chargeType != existingRule.chargeType) {
      throw StateError(
        'Charge Type cannot be changed on an existing billing rule. '
        'Create a new billing rule instead.',
      );
    }

    if (request.valueType != existingRule.valueType) {
      throw StateError(
        'Value Type cannot be changed on an existing billing rule. '
        'Create a new billing rule instead.',
      );
    }

    _validateAmount(valueType: request.valueType, amount: request.amount);
    _validateTitle(chargeType: request.chargeType, title: request.title);

    final existingStart = _ruleEffectiveFrom(existingRule);
    final effectiveFrom = _normalizeMonthStart(request.effectiveFrom);

    final effectiveTo = request.valueType == BillingValueType.variable
        ? _nextMonthStart(effectiveFrom)
        : request.effectiveTo == null
        ? null
        : _normalizeMonthStart(request.effectiveTo!);

    _validateEffectiveDates(
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
    );

    // SAME VERSION UPDATE
    if (existingStart.isAtSameMomentAs(effectiveFrom)) {
      final relatedRulesSnapshot = await _getRelatedRules(
        ownerId: trueOwnerId,
        propertyId: existingRule.propertyId,
        scopeType: existingRule.scopeType,
        scopeId: existingRule.scopeId,
        chargeType: existingRule.chargeType,
      );

      final relatedRules = relatedRulesSnapshot.docs
          .map(BillingRuleModel.fromFirestore)
          .toList();

      _validateSameVersionUpdate(
        existingRule: existingRule,
        effectiveFrom: effectiveFrom,
        effectiveTo: effectiveTo,
        relatedRules: relatedRules,
      );

      final now = DateTime.now();

      final updatedRule = BillingRuleModel(
        id: existingRule.id,
        ownerId: existingRule.ownerId,
        propertyId: existingRule.propertyId,
        scopeType: existingRule.scopeType,
        scopeId: existingRule.scopeId,
        chargeType: existingRule.chargeType,
        valueType: existingRule.valueType,
        amount: request.amount,
        title: _normalizeNullableString(request.title),
        effectiveFrom: effectiveFrom,
        effectiveTo: effectiveTo,
        isActive: request.isActive,
        createdAt: existingRule.createdAt,
        updatedAt: now,
      );

      await _firestore.runTransaction((transaction) async {
        final currentSnapshot = await transaction.get(existingDocument);
        if (!currentSnapshot.exists) {
          throw StateError('Billing rule no longer exists.');
        }

        final currentRule = BillingRuleModel.fromFirestore(currentSnapshot);
        if (currentRule.chargeType != existingRule.chargeType ||
            currentRule.valueType != existingRule.valueType ||
            !_ruleEffectiveFrom(currentRule).isAtSameMomentAs(existingStart)) {
          throw StateError(
            'The billing rule changed while the operation was being processed. Reload it and try again.',
          );
        }

        transaction.update(existingDocument, updatedRule.toFirestore());
      });

      return updatedRule;
    }

    // NEW VERSION UPDATE
    if (effectiveFrom.isBefore(existingStart)) {
      throw ArgumentError(
        'New effective date cannot be before the existing billing rule effective date.',
      );
    }

    final relatedRulesSnapshot = await _getRelatedRules(
      ownerId: trueOwnerId,
      propertyId: existingRule.propertyId,
      scopeType: existingRule.scopeType,
      scopeId: existingRule.scopeId,
      chargeType: existingRule.chargeType,
    );

    final relatedRules = relatedRulesSnapshot.docs
        .map(BillingRuleModel.fromFirestore)
        .toList();

    _validateNewRuleVersion(
      rules: relatedRules,
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      valueType: existingRule.valueType,
      ignoredRuleId: existingRule.id,
    );

    final previousFixedRule = existingRule.valueType == BillingValueType.fixed
        ? _findPreviousRule(
            rules: relatedRules,
            effectiveFrom: effectiveFrom,
            valueType: BillingValueType.fixed,
            ignoredRuleId: existingRule.id,
          )
        : null;

    final nextFixedRule = existingRule.valueType == BillingValueType.fixed
        ? _findNextRule(
            rules: relatedRules,
            effectiveFrom: effectiveFrom,
            valueType: BillingValueType.fixed,
            ignoredRuleId: existingRule.id,
          )
        : null;

    final now = DateTime.now();
    final newDocument = _collection.doc();

    final newRule = BillingRuleModel(
      id: newDocument.id,
      ownerId: existingRule.ownerId,
      propertyId: existingRule.propertyId,
      scopeType: existingRule.scopeType,
      scopeId: existingRule.scopeId,
      chargeType: existingRule.chargeType,
      valueType: existingRule.valueType,
      amount: request.amount,
      title: _normalizeNullableString(request.title),
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      isActive: request.isActive,
      createdAt: now,
      updatedAt: now,
    );

    await _firestore.runTransaction((transaction) async {
      final currentExistingSnapshot = await transaction.get(existingDocument);
      if (!currentExistingSnapshot.exists) {
        throw StateError('Billing rule no longer exists.');
      }

      final currentExistingRule = BillingRuleModel.fromFirestore(
        currentExistingSnapshot,
      );

      final currentExistingStart = _ruleEffectiveFrom(currentExistingRule);
      final currentExistingEnd = _ruleEffectiveTo(currentExistingRule);

      if (currentExistingRule.chargeType != existingRule.chargeType ||
          currentExistingRule.valueType != existingRule.valueType ||
          !currentExistingStart.isAtSameMomentAs(existingStart)) {
        throw StateError(
          'The billing rule changed while the operation was being processed. Reload it and try again.',
        );
      }

      DocumentSnapshot<JsonMap>? previousSnapshot;

      if (previousFixedRule != null &&
          _shouldClosePreviousRule(previousFixedRule, effectiveFrom)) {
        previousSnapshot = await transaction.get(
          _collection.doc(previousFixedRule.id),
        );

        if (!previousSnapshot.exists) {
          throw StateError('The previous billing rule no longer exists.');
        }

        final currentPreviousRule = BillingRuleModel.fromFirestore(
          previousSnapshot,
        );

        _validatePreviousRuleStillMatches(
          currentPreviousRule,
          previousFixedRule,
          effectiveFrom,
        );
      }

      if (nextFixedRule != null) {
        final nextSnapshot = await transaction.get(
          _collection.doc(nextFixedRule.id),
        );

        if (!nextSnapshot.exists) {
          throw StateError('The future billing rule no longer exists.');
        }

        final currentNextRule = BillingRuleModel.fromFirestore(nextSnapshot);

        if (!_ruleEffectiveFrom(
          currentNextRule,
        ).isAtSameMomentAs(_ruleEffectiveFrom(nextFixedRule))) {
          throw StateError(
            'The future billing rule changed while the operation was being processed.',
          );
        }
      }

      if (previousSnapshot != null && previousFixedRule != null) {
        transaction.update(_collection.doc(previousFixedRule.id), {
          'effectiveTo': Timestamp.fromDate(effectiveFrom),
          'isActive': false,
          'updatedAt': Timestamp.fromDate(now),
        });
      }

      if (currentExistingRule.valueType == BillingValueType.fixed &&
          currentExistingStart.isBefore(effectiveFrom) &&
          (currentExistingEnd == null ||
              effectiveFrom.isBefore(currentExistingEnd))) {
        transaction.update(existingDocument, {
          'effectiveTo': Timestamp.fromDate(effectiveFrom),
          'isActive': false,
          'updatedAt': Timestamp.fromDate(now),
        });
      }

      transaction.set(newDocument, newRule.toFirestore());
    });

    return newRule;
  }

  // ===========================================================================
  // DEACTIVATE (OWNER OR ACTIVE MANAGER)
  // ===========================================================================

  Future<void> deactivateBillingRule({
    required String ruleId,
    required String ownerId,
  }) async {
    final normalizedRuleId = ruleId.trim();
    final passedOwnerId = ownerId.trim();

    _validateRequiredId(normalizedRuleId, 'Billing rule ID');
    _validateRequiredId(passedOwnerId, 'Owner ID');

    final document = _collection.doc(normalizedRuleId);
    final snapshot = await document.get();

    if (!snapshot.exists) {
      throw StateError('Billing rule not found.');
    }

    final existingRule = BillingRuleModel.fromFirestore(snapshot);
    final allowed = await _canManagePropertyRules(
      propertyOwnerId: existingRule.ownerId,
      propertyId: existingRule.propertyId,
    );

    if (!allowed) {
      throw StateError('You are not allowed to deactivate this billing rule.');
    }

    if (!existingRule.isActive) {
      return;
    }

    await document.update({
      'isActive': false,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // ===========================================================================
  // RELATED RULES & HELPERS
  // ===========================================================================

  Future<QuerySnapshot<JsonMap>> _getRelatedRules({
    required String ownerId,
    required String propertyId,
    required BillingScopeType scopeType,
    required String scopeId,
    required BillingChargeType chargeType,
  }) {
    return _collection
        .where('ownerId', isEqualTo: ownerId)
        .where('propertyId', isEqualTo: propertyId)
        .where('scopeType', isEqualTo: scopeType.name)
        .where('scopeId', isEqualTo: scopeId)
        .where('chargeType', isEqualTo: chargeType.name)
        .limit(100)
        .get();
  }

  BillingRuleModel? _findPreviousRule({
    required List<BillingRuleModel> rules,
    required DateTime effectiveFrom,
    BillingValueType? valueType,
    String? ignoredRuleId,
  }) {
    BillingRuleModel? previous;

    for (final rule in rules) {
      if (ignoredRuleId != null && rule.id == ignoredRuleId) {
        continue;
      }
      if (valueType != null && rule.valueType != valueType) {
        continue;
      }

      final ruleStart = _ruleEffectiveFrom(rule);
      if (!ruleStart.isBefore(effectiveFrom)) {
        continue;
      }

      if (previous == null || ruleStart.isAfter(_ruleEffectiveFrom(previous))) {
        previous = rule;
      }
    }

    return previous;
  }

  BillingRuleModel? _findNextRule({
    required List<BillingRuleModel> rules,
    required DateTime effectiveFrom,
    BillingValueType? valueType,
    String? ignoredRuleId,
  }) {
    BillingRuleModel? next;

    for (final rule in rules) {
      if (ignoredRuleId != null && rule.id == ignoredRuleId) {
        continue;
      }
      if (valueType != null && rule.valueType != valueType) {
        continue;
      }

      final ruleStart = _ruleEffectiveFrom(rule);
      if (!ruleStart.isAfter(effectiveFrom)) {
        continue;
      }

      if (next == null || ruleStart.isBefore(_ruleEffectiveFrom(next))) {
        next = rule;
      }
    }

    return next;
  }

  bool _shouldClosePreviousRule(
    BillingRuleModel previousRule,
    DateTime newEffectiveFrom,
  ) {
    if (previousRule.valueType != BillingValueType.fixed) {
      return false;
    }
    final previousEnd = _ruleEffectiveTo(previousRule);
    if (previousEnd == null) {
      return true;
    }
    return newEffectiveFrom.isBefore(previousEnd);
  }

  void _validateNewRuleVersion({
    required List<BillingRuleModel> rules,
    required DateTime effectiveFrom,
    required DateTime? effectiveTo,
    required BillingValueType valueType,
    String? ignoredRuleId,
  }) {
    for (final rule in rules) {
      if (ignoredRuleId != null && rule.id == ignoredRuleId) {
        continue;
      }

      final sameStart = _ruleEffectiveFrom(
        rule,
      ).isAtSameMomentAs(effectiveFrom);

      if (sameStart && rule.valueType == valueType) {
        if (valueType == BillingValueType.variable) {
          throw StateError(
            'A variable billing rule already exists for this month.',
          );
        }

        throw StateError(
          'A fixed billing rule version with the same effective date already exists.',
        );
      }
    }

    if (valueType == BillingValueType.variable) {
      for (final rule in rules) {
        if (ignoredRuleId != null && rule.id == ignoredRuleId) {
          continue;
        }
        if (rule.valueType != BillingValueType.variable) {
          continue;
        }

        if (_periodsOverlap(
          firstStart: effectiveFrom,
          firstEnd: effectiveTo,
          secondStart: _ruleEffectiveFrom(rule),
          secondEnd: _ruleEffectiveTo(rule),
        )) {
          throw StateError(
            'The variable billing rule overlaps another variable billing rule.',
          );
        }
      }
      return;
    }

    final fixedRules = rules
        .where(
          (rule) =>
              rule.valueType == BillingValueType.fixed &&
              (ignoredRuleId == null || rule.id != ignoredRuleId),
        )
        .toList();

    final previousFixedRule = _findPreviousRule(
      rules: fixedRules,
      effectiveFrom: effectiveFrom,
      valueType: BillingValueType.fixed,
      ignoredRuleId: ignoredRuleId,
    );

    final nextFixedRule = _findNextRule(
      rules: fixedRules,
      effectiveFrom: effectiveFrom,
      valueType: BillingValueType.fixed,
      ignoredRuleId: ignoredRuleId,
    );

    if (nextFixedRule != null) {
      if (effectiveTo == null) {
        throw StateError(
          'The new fixed billing rule must end before the next scheduled fixed billing rule.',
        );
      }

      if (effectiveTo.isAfter(_ruleEffectiveFrom(nextFixedRule))) {
        throw StateError(
          'The new fixed billing rule overlaps a future fixed billing rule version.',
        );
      }
    }

    for (final rule in fixedRules) {
      if (previousFixedRule != null && rule.id == previousFixedRule.id) {
        continue;
      }

      if (_periodsOverlap(
        firstStart: effectiveFrom,
        firstEnd: effectiveTo,
        secondStart: _ruleEffectiveFrom(rule),
        secondEnd: _ruleEffectiveTo(rule),
      )) {
        throw StateError(
          'The new fixed billing rule overlaps an existing fixed billing rule version.',
        );
      }
    }
  }

  void _validatePreviousRuleStillMatches(
    BillingRuleModel current,
    BillingRuleModel expected,
    DateTime newEffectiveFrom,
  ) {
    if (current.id != expected.id ||
        !_ruleEffectiveFrom(
          current,
        ).isAtSameMomentAs(_ruleEffectiveFrom(expected))) {
      throw StateError(
        'Billing rule changed while the operation was being processed. Reload and try again.',
      );
    }

    final currentEnd = _ruleEffectiveTo(current);
    if (current.valueType != BillingValueType.fixed ||
        (currentEnd != null && !newEffectiveFrom.isBefore(currentEnd))) {
      throw StateError('Billing rule versions would overlap.');
    }
  }

  void _validateSameVersionUpdate({
    required BillingRuleModel existingRule,
    required DateTime effectiveFrom,
    required DateTime? effectiveTo,
    required List<BillingRuleModel> relatedRules,
  }) {
    for (final rule in relatedRules) {
      if (rule.id == existingRule.id ||
          rule.valueType != existingRule.valueType) {
        continue;
      }

      if (_periodsOverlap(
        firstStart: effectiveFrom,
        firstEnd: effectiveTo,
        secondStart: _ruleEffectiveFrom(rule),
        secondEnd: _ruleEffectiveTo(rule),
      )) {
        if (existingRule.valueType == BillingValueType.variable) {
          throw StateError(
            'The updated variable billing rule overlaps another variable billing rule.',
          );
        }

        throw StateError(
          'The updated fixed billing rule would overlap another fixed billing rule version.',
        );
      }
    }
  }

  bool _periodsOverlap({
    required DateTime firstStart,
    required DateTime? firstEnd,
    required DateTime secondStart,
    required DateTime? secondEnd,
  }) {
    final firstStartsBeforeSecondEnds =
        secondEnd == null || firstStart.isBefore(secondEnd);
    final firstEndsAfterSecondStarts =
        firstEnd == null || firstEnd.isAfter(secondStart);
    return firstStartsBeforeSecondEnds && firstEndsAfterSecondStarts;
  }

  void _validateRequiredId(String value, String label) {
    if (value.trim().isEmpty) {
      throw ArgumentError('$label cannot be empty.');
    }
  }

  void _validateAmount({
    required BillingValueType valueType,
    required double? amount,
  }) {
    if (amount == null || amount.isNaN || amount.isInfinite || amount < 0) {
      throw ArgumentError(
        '${valueType == BillingValueType.fixed ? 'Fixed' : 'Variable'} billing amount must be a valid number that is zero or greater.',
      );
    }
  }

  void _validateTitle({
    required BillingChargeType chargeType,
    required String? title,
  }) {
    if (chargeType != BillingChargeType.other) {
      return;
    }
    if (title == null || title.trim().isEmpty) {
      throw ArgumentError('A title is required for the Other billing type.');
    }
  }

  void _validateEffectiveDates({
    required DateTime effectiveFrom,
    required DateTime? effectiveTo,
  }) {
    if (effectiveTo == null) {
      return;
    }
    if (!effectiveTo.isAfter(effectiveFrom)) {
      throw ArgumentError(
        'Effective end date must be after the effective start date.',
      );
    }
  }

  DateTime _ruleEffectiveFrom(BillingRuleModel rule) =>
      _normalizeMonthStart(rule.effectiveFrom);

  DateTime? _ruleEffectiveTo(BillingRuleModel rule) =>
      rule.effectiveTo == null ? null : _normalizeMonthStart(rule.effectiveTo!);

  DateTime _normalizeMonthStart(DateTime date) =>
      DateTime(date.year, date.month, 1);

  DateTime _nextMonthStart(DateTime date) =>
      DateTime(date.year, date.month + 1, 1);

  String? _normalizeNullableString(String? value) {
    if (value == null) {
      return null;
    }
    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }
}
