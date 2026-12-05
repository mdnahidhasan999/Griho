// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/billing_rule.dart';

typedef BillingRuleMap = Map<String, dynamic>;

class BillingRuleModel extends BillingRule {
  const BillingRuleModel({
    required super.id,
    required super.ownerId,
    required super.propertyId,
    required super.scopeType,
    required super.scopeId,
    required super.chargeType,
    required super.valueType,
    required super.amount,
    super.title,
    required super.effectiveFrom,
    super.effectiveTo,
    required super.isActive,
    required super.createdAt,
    required super.updatedAt,
  });

  factory BillingRuleModel.fromEntity(BillingRule rule) {
    if (rule is BillingRuleModel) {
      return rule;
    }

    return BillingRuleModel(
      id: rule.id,
      ownerId: rule.ownerId,
      propertyId: rule.propertyId,
      scopeType: rule.scopeType,
      scopeId: rule.scopeId,
      chargeType: rule.chargeType,
      valueType: rule.valueType,
      amount: rule.amount,
      title: rule.title,
      effectiveFrom: rule.effectiveFrom,
      effectiveTo: rule.effectiveTo,
      isActive: rule.isActive,
      createdAt: rule.createdAt,
      updatedAt: rule.updatedAt,
    );
  }

  factory BillingRuleModel.fromFirestore(DocumentSnapshot<BillingRuleMap> doc) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Billing rule document ${doc.id} has no data.');
    }

    return BillingRuleModel.fromMap(data, id: doc.id);
  }

  factory BillingRuleModel.fromMap(BillingRuleMap data, {required String id}) {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      throw StateError('Billing rule document ID cannot be empty.');
    }

    return BillingRuleModel(
      id: normalizedId,
      ownerId: _readRequiredString(data, 'ownerId'),
      propertyId: _readRequiredString(data, 'propertyId'),
      scopeType: _readEnum(
        data,
        'scopeType',
        BillingScopeType.values,
        'billing scope type',
      ),
      scopeId: _readRequiredString(data, 'scopeId'),
      chargeType: _readEnum(
        data,
        'chargeType',
        BillingChargeType.values,
        'billing charge type',
      ),
      valueType: _readEnum(
        data,
        'valueType',
        BillingValueType.values,
        'billing value type',
      ),
      amount: _readRequiredDouble(data, 'amount'),
      title: _readOptionalString(data, 'title'),
      effectiveFrom: _readRequiredDateTime(data, 'effectiveFrom'),
      effectiveTo: _readOptionalDateTime(data, 'effectiveTo'),
      isActive: _readRequiredBool(data, 'isActive'),
      createdAt: _readRequiredDateTime(data, 'createdAt'),
      updatedAt: _readRequiredDateTime(data, 'updatedAt'),
    );
  }

  BillingRuleMap toFirestore() {
    final normalizedTitle = title?.trim();

    return {
      'ownerId': ownerId.trim(),
      'propertyId': propertyId.trim(),
      'scopeType': scopeType.name,
      'scopeId': scopeId.trim(),
      'chargeType': chargeType.name,
      'valueType': valueType.name,
      'amount': amount,
      'title': normalizedTitle == null || normalizedTitle.isEmpty
          ? null
          : normalizedTitle,
      'effectiveFrom': Timestamp.fromDate(effectiveFrom),
      'effectiveTo': effectiveTo == null
          ? null
          : Timestamp.fromDate(effectiveTo!),
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  static String _readRequiredString(BillingRuleMap data, String field) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Billing rule field "$field" is missing or invalid.');
    }

    return value.trim();
  }

  static String? _readOptionalString(BillingRuleMap data, String field) {
    final value = data[field];

    if (value == null) {
      return null;
    }

    if (value is! String) {
      throw StateError('Billing rule field "$field" is invalid.');
    }

    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  static double _readRequiredDouble(BillingRuleMap data, String field) {
    final value = data[field];

    if (value is! num) {
      throw StateError('Billing rule field "$field" is missing or invalid.');
    }

    final result = value.toDouble();

    if (!result.isFinite) {
      throw StateError('Billing rule field "$field" is invalid.');
    }

    if (result < 0) {
      throw StateError('Billing rule field "$field" cannot be negative.');
    }

    return result;
  }

  static bool _readRequiredBool(BillingRuleMap data, String field) {
    final value = data[field];

    if (value is! bool) {
      throw StateError('Billing rule field "$field" is missing or invalid.');
    }

    return value;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) {
        return DateTime.tryParse(trimmed);
      }
    }
    return null;
  }

  static DateTime _readRequiredDateTime(BillingRuleMap data, String field) {
    final parsed = _parseDateTime(data[field]);

    if (parsed == null) {
      throw StateError('Billing rule field "$field" is missing or invalid.');
    }

    return parsed;
  }

  static DateTime? _readOptionalDateTime(BillingRuleMap data, String field) {
    final value = data[field];

    if (value == null) {
      return null;
    }

    final parsed = _parseDateTime(value);

    if (parsed == null) {
      throw StateError('Billing rule field "$field" is invalid.');
    }

    return parsed;
  }

  static T _readEnum<T extends Enum>(
    BillingRuleMap data,
    String field,
    List<T> values,
    String label,
  ) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Billing rule field "$field" is missing or invalid.');
    }

    final normalized = value.trim();

    for (final item in values) {
      if (item.name == normalized) {
        return item;
      }
    }

    throw StateError('Unknown $label: $normalized');
  }
}
