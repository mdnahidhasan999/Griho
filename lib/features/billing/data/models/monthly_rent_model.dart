// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/billing_rule.dart';
import '../../domain/entities/monthly_bill.dart';

typedef JsonMap = Map<String, dynamic>;

/// Maps documents from `monthlyRents` into the common [MonthlyBill] entity.
///
/// Rent documents have a different schema from `monthlyBills` (for example,
/// they may contain `monthlyRate` and `rentRateId` instead of `sourceRuleId`,
/// `type`, `valueType`, and `paidAmount`).
class MonthlyRentModel extends MonthlyBill {
  const MonthlyRentModel({
    required super.id,
    required super.ownerId,
    required super.propertyId,
    required super.floorId,
    required super.unitId,
    required super.tenantId,
    super.tenantUserId,
    required super.sourceRuleId,
    super.tenancyHistoryId,
    super.title,
    super.ruleScopeType = BillingScopeType.unit,
    super.ruleScopeId,
    super.ruleSnapshot,
    required super.amount,
    required super.paidAmount,
    required super.billingPeriodStart,
    required super.billingPeriodEnd,
    required super.dueDate,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
  }) : super(
         billCollection: 'monthlyRents',
         type: MonthlyBillType.rent,
         valueType: BillingValueType.fixed,
       );

  factory MonthlyRentModel.fromFirestore(DocumentSnapshot<JsonMap> document) {
    final data = document.data();

    if (data == null) {
      throw StateError('Monthly rent document ${document.id} has no data.');
    }

    return MonthlyRentModel.fromMap(data, id: document.id);
  }

  factory MonthlyRentModel.fromMap(JsonMap data, {required String id}) {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      throw StateError('Monthly rent document ID cannot be empty.');
    }

    final unitId = _readRequiredString(data, 'unitId');
    final amount = _readNumber(data, 'amount');
    final status = _readStatus(data['status']);

    final paidAmount = _readOptionalNumber(
      data,
      'paidAmount',
      defaultValue: status == MonthlyBillStatus.paid ? amount : 0.0,
    );

    final billingPeriodStart = _readDate(data, 'billingPeriodStart');
    final billingPeriodEnd = _readDate(data, 'billingPeriodEnd');
    final createdAt =
        _readOptionalDate(data, 'createdAt') ?? billingPeriodStart;
    final updatedAt = _readOptionalDate(data, 'updatedAt') ?? createdAt;

    return MonthlyRentModel(
      id: normalizedId,
      ownerId: _readRequiredString(data, 'ownerId'),
      propertyId: _readRequiredString(data, 'propertyId'),
      // `monthlyRents` documents may omit `floorId`; empty string is used
      // only for the common display entity and not for payment validation.
      floorId: _readOptionalString(data, 'floorId') ?? '',
      unitId: unitId,
      tenantId: _readRequiredString(data, 'tenantId'),
      tenantUserId: _readOptionalString(data, 'tenantUserId'),
      sourceRuleId:
          _readOptionalString(data, 'rentRateId') ??
          _readOptionalString(data, 'sourceRuleId') ??
          normalizedId,
      tenancyHistoryId: _readOptionalString(data, 'tenancyHistoryId'),
      title: _readOptionalString(data, 'title'),
      ruleScopeType: BillingScopeType.unit,
      ruleScopeId: _readOptionalString(data, 'ruleScopeId') ?? unitId,
      ruleSnapshot: _extractRuleSnapshot(data),
      amount: amount,
      paidAmount: paidAmount,
      billingPeriodStart: billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd,
      dueDate: _readDate(data, 'dueDate'),
      status: status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  static JsonMap? _extractRuleSnapshot(JsonMap data) {
    final explicit = data['ruleSnapshot'];
    if (explicit is JsonMap) {
      return JsonMap.unmodifiable(explicit);
    }
    if (explicit is Map) {
      return JsonMap.unmodifiable(
        explicit.map((key, value) => MapEntry(key.toString(), value)),
      );
    }

    const metadataKeys = [
      'rentRateId',
      'monthlyRate',
      'chargeableDays',
      'daysInBillingPeriod',
      'prorationFactor',
      'chargePeriodStart',
      'chargePeriodEnd',
    ];

    final snapshot = <String, dynamic>{};
    for (final key in metadataKeys) {
      final value = data[key];
      if (value != null) {
        snapshot[key] = value is Timestamp
            ? value.toDate().toIso8601String()
            : value;
      }
    }

    return snapshot.isEmpty ? null : JsonMap.unmodifiable(snapshot);
  }

  static String _readRequiredString(JsonMap data, String field) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Monthly rent field "$field" is missing or invalid.');
    }

    return value.trim();
  }

  static String? _readOptionalString(JsonMap data, String field) {
    final value = data[field];

    if (value is! String) {
      return null;
    }

    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  static double _readNumber(JsonMap data, String field) {
    final value = data[field];

    if (value is! num) {
      throw StateError('Monthly rent field "$field" is missing or invalid.');
    }

    final result = value.toDouble();

    if (!result.isFinite || result < 0) {
      throw StateError('Monthly rent field "$field" has an invalid amount.');
    }

    return result;
  }

  static double _readOptionalNumber(
    JsonMap data,
    String field, {
    required double defaultValue,
  }) {
    final value = data[field];

    if (value == null) {
      return defaultValue;
    }

    if (value is! num) {
      throw StateError('Monthly rent field "$field" is invalid.');
    }

    final result = value.toDouble();

    if (!result.isFinite || result < 0) {
      throw StateError('Monthly rent field "$field" is invalid.');
    }

    return result;
  }

  static DateTime? _parseDate(Object? value) {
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

  static DateTime _readDate(JsonMap data, String field) {
    final parsed = _parseDate(data[field]);

    if (parsed == null) {
      throw StateError('Monthly rent field "$field" is missing or invalid.');
    }

    return parsed;
  }

  static DateTime? _readOptionalDate(JsonMap data, String field) {
    return _parseDate(data[field]);
  }

  static MonthlyBillStatus _readStatus(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      throw StateError('Monthly rent status is missing or invalid.');
    }

    final normalized = value.trim();

    for (final status in MonthlyBillStatus.values) {
      if (status.name == normalized) {
        return status;
      }
    }

    throw StateError('Unknown monthly rent status: $normalized');
  }
}
