// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../rents/domain/entities/monthly_rent.dart';
import '../../domain/entities/billing_rule.dart';
import '../../domain/entities/monthly_bill.dart';

typedef JsonMap = Map<String, dynamic>;

class MonthlyBillModel extends MonthlyBill {
  const MonthlyBillModel({
    required super.id,
    super.billCollection = 'monthlyBills',
    required super.ownerId,
    required super.propertyId,
    required super.floorId,
    required super.unitId,
    required super.tenantId,
    super.tenantUserId,
    super.tenancyHistoryId,
    super.title,
    super.ruleScopeType,
    super.ruleScopeId,
    super.ruleSnapshot,
    super.overriddenFromRuleId,
    super.overriddenFromAmount,
    required super.sourceRuleId,
    required super.type,
    required super.valueType,
    required super.amount,
    required super.paidAmount,
    required super.billingPeriodStart,
    required super.billingPeriodEnd,
    required super.dueDate,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
  });

  // ==========================================================================
  // FROM ENTITY
  // ==========================================================================

  factory MonthlyBillModel.fromEntity(MonthlyBill bill) {
    if (bill is MonthlyBillModel) {
      return bill;
    }

    return MonthlyBillModel(
      id: bill.id,
      billCollection: bill.billCollection,
      ownerId: bill.ownerId,
      propertyId: bill.propertyId,
      floorId: bill.floorId,
      unitId: bill.unitId,
      tenantId: bill.tenantId,
      tenantUserId: bill.tenantUserId,
      tenancyHistoryId: bill.tenancyHistoryId,
      title: bill.title,
      ruleScopeType: bill.ruleScopeType,
      ruleScopeId: bill.ruleScopeId,
      ruleSnapshot: bill.ruleSnapshot == null
          ? null
          : JsonMap.unmodifiable(bill.ruleSnapshot!),
      overriddenFromRuleId: bill.overriddenFromRuleId,
      overriddenFromAmount: bill.overriddenFromAmount,
      sourceRuleId: bill.sourceRuleId,
      type: bill.type,
      valueType: bill.valueType,
      amount: bill.amount,
      paidAmount: bill.paidAmount,
      billingPeriodStart: bill.billingPeriodStart,
      billingPeriodEnd: bill.billingPeriodEnd,
      dueDate: bill.dueDate,
      status: bill.status,
      createdAt: bill.createdAt,
      updatedAt: bill.updatedAt,
    );
  }

  // ==========================================================================
  // FROM FIRESTORE / MAP
  // ==========================================================================

  factory MonthlyBillModel.fromFirestore(DocumentSnapshot<JsonMap> doc) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Monthly bill document ${doc.id} has no data.');
    }

    return MonthlyBillModel.fromMap(
      data,
      id: doc.id,
      billCollection: 'monthlyBills',
    );
  }

  factory MonthlyBillModel.fromMap(
    JsonMap data, {
    required String id,
    String billCollection = 'monthlyBills',
  }) {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      throw StateError('Monthly bill document ID cannot be empty.');
    }

    final normalizedCollection = billCollection.trim().isEmpty
        ? 'monthlyBills'
        : billCollection.trim();

    final createdAt = _readTimestampWithFallback(
      data,
      'createdAt',
      fallback: DateTime.now(),
    );
    final updatedAt = _readTimestampWithFallback(
      data,
      'updatedAt',
      fallback: createdAt,
    );

    return MonthlyBillModel(
      id: normalizedId,
      billCollection: normalizedCollection,
      ownerId: _readRequiredString(data, 'ownerId'),
      propertyId: _readRequiredString(data, 'propertyId'),
      floorId: _readOptionalString(data, 'floorId') ?? '',
      unitId: _readRequiredString(data, 'unitId'),
      tenantId: _readRequiredString(data, 'tenantId'),
      tenantUserId: _readOptionalString(data, 'tenantUserId'),
      tenancyHistoryId: _readOptionalString(data, 'tenancyHistoryId'),
      title: _readOptionalString(data, 'title'),
      ruleScopeType: _readOptionalScopeType(data, 'ruleScopeType'),
      ruleScopeId: _readOptionalString(data, 'ruleScopeId'),
      ruleSnapshot: _readOptionalMap(data, 'ruleSnapshot'),
      overriddenFromRuleId: _readOptionalString(data, 'overriddenFromRuleId'),
      overriddenFromAmount: _readOptionalDouble(data, 'overriddenFromAmount'),
      sourceRuleId: _readRequiredString(data, 'sourceRuleId'),
      type: _readEnum(
        data,
        'type',
        MonthlyBillType.values,
        'monthly bill type',
      ),
      valueType: _readEnum(
        data,
        'valueType',
        BillingValueType.values,
        'billing value type',
      ),
      amount: _readRequiredDouble(data, 'amount'),
      paidAmount: _readRequiredDouble(data, 'paidAmount', defaultValue: 0.0),
      billingPeriodStart: _readRequiredDateTime(data, 'billingPeriodStart'),
      billingPeriodEnd: _readRequiredDateTime(data, 'billingPeriodEnd'),
      dueDate: _readRequiredDateTime(data, 'dueDate'),
      status: _readEnum(
        data,
        'status',
        MonthlyBillStatus.values,
        'monthly bill status',
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  // ==========================================================================
  // FROM MONTHLY RENT (COMBINED RENT + BILL ADAPTER)
  // ==========================================================================

  factory MonthlyBillModel.fromMonthlyRent(
    MonthlyRent rent, {
    String floorId = '',
  }) {
    final rentTitle = rent.isProrated
        ? 'House rent (${rent.chargeableDays}/${rent.daysInBillingPeriod} days)'
        : 'House rent';

    return MonthlyBillModel(
      id: rent.id,
      billCollection: 'monthlyRents',
      ownerId: rent.ownerId,
      propertyId: rent.propertyId,
      floorId: floorId.trim(),
      unitId: rent.unitId,
      tenantId: rent.tenantId,
      tenantUserId: rent.tenantUserId,
      sourceRuleId: rent.rentRateId,
      title: rentTitle,
      ruleScopeType: BillingScopeType.unit,
      ruleScopeId: rent.unitId,
      ruleSnapshot: JsonMap.unmodifiable({
        'rentRateId': rent.rentRateId,
        'monthlyRate': rent.monthlyRate,
        'chargeableDays': rent.chargeableDays,
        'daysInBillingPeriod': rent.daysInBillingPeriod,
        'prorationFactor': rent.prorationFactor,
        'chargePeriodStart': rent.chargePeriodStart.toIso8601String(),
        'chargePeriodEnd': rent.chargePeriodEnd.toIso8601String(),
      }),
      type: MonthlyBillType.rent,
      valueType: BillingValueType.fixed,
      amount: rent.amount,
      paidAmount: rent.paidAmount,
      billingPeriodStart: rent.billingPeriodStart,
      billingPeriodEnd: rent.billingPeriodEnd,
      dueDate: rent.dueDate,
      status: _mapRentStatus(rent.status),
      createdAt: rent.createdAt,
      updatedAt: rent.updatedAt,
    );
  }

  static MonthlyBillStatus _mapRentStatus(MonthlyRentStatus rentStatus) =>
      switch (rentStatus) {
        MonthlyRentStatus.unpaid => MonthlyBillStatus.unpaid,
        MonthlyRentStatus.partiallyPaid => MonthlyBillStatus.partiallyPaid,
        MonthlyRentStatus.paid => MonthlyBillStatus.paid,
        MonthlyRentStatus.overdue => MonthlyBillStatus.overdue,
        MonthlyRentStatus.cancelled => MonthlyBillStatus.cancelled,
      };

  // ==========================================================================
  // TO FIRESTORE
  // ==========================================================================

  JsonMap toFirestore() {
    return {
      'ownerId': ownerId.trim(),
      'propertyId': propertyId.trim(),
      'floorId': floorId.trim(),
      'unitId': unitId.trim(),
      'tenantId': tenantId.trim(),
      'tenantUserId': _normalizeOptionalString(tenantUserId),
      'tenancyHistoryId': _normalizeOptionalString(tenancyHistoryId),
      'title': _normalizeOptionalString(title),
      'ruleScopeType': ruleScopeType?.name,
      'ruleScopeId': _normalizeOptionalString(ruleScopeId),
      'ruleSnapshot': ruleSnapshot == null ? null : JsonMap.from(ruleSnapshot!),
      'overriddenFromRuleId': _normalizeOptionalString(overriddenFromRuleId),
      'overriddenFromAmount': overriddenFromAmount,
      'sourceRuleId': sourceRuleId.trim(),
      'type': type.name,
      'valueType': valueType.name,
      'amount': amount,
      'paidAmount': paidAmount,
      'billingPeriodStart': Timestamp.fromDate(billingPeriodStart),
      'billingPeriodEnd': Timestamp.fromDate(billingPeriodEnd),
      'dueDate': Timestamp.fromDate(dueDate),
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // ==========================================================================
  // COPY WITH MODEL
  // ==========================================================================

  MonthlyBillModel copyWithModel({
    String? id,
    String? billCollection,
    String? ownerId,
    String? propertyId,
    String? floorId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    String? tenancyHistoryId,
    bool clearTenancyHistoryId = false,
    String? title,
    bool clearTitle = false,
    BillingScopeType? ruleScopeType,
    String? ruleScopeId,
    JsonMap? ruleSnapshot,
    String? overriddenFromRuleId,
    double? overriddenFromAmount,
    String? sourceRuleId,
    MonthlyBillType? type,
    BillingValueType? valueType,
    double? amount,
    double? paidAmount,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
    MonthlyBillStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearTenantUserId = false,
  }) {
    final nextSnapshot = ruleSnapshot ?? this.ruleSnapshot;

    return MonthlyBillModel(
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
      tenancyHistoryId: clearTenancyHistoryId
          ? null
          : tenancyHistoryId ?? this.tenancyHistoryId,
      title: clearTitle ? null : title ?? this.title,
      ruleScopeType: ruleScopeType ?? this.ruleScopeType,
      ruleScopeId: ruleScopeId ?? this.ruleScopeId,
      ruleSnapshot: nextSnapshot == null
          ? null
          : JsonMap.unmodifiable(nextSnapshot),
      overriddenFromRuleId: overriddenFromRuleId ?? this.overriddenFromRuleId,
      overriddenFromAmount: overriddenFromAmount ?? this.overriddenFromAmount,
      sourceRuleId: sourceRuleId ?? this.sourceRuleId,
      type: type ?? this.type,
      valueType: valueType ?? this.valueType,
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

  // ==========================================================================
  // READ HELPERS
  // ==========================================================================

  static String? _normalizeOptionalString(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  static String _readRequiredString(JsonMap data, String field) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Monthly bill field "$field" is missing or invalid.');
    }

    return value.trim();
  }

  static String? _readOptionalString(JsonMap data, String field) {
    final value = data[field];

    if (value == null) {
      return null;
    }

    if (value is! String) {
      throw StateError('Monthly bill field "$field" is invalid.');
    }

    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  static double _readRequiredDouble(
    JsonMap data,
    String field, {
    double? defaultValue,
  }) {
    final value = data[field];

    if (value == null && defaultValue != null) {
      return defaultValue;
    }

    if (value is! num) {
      throw StateError('Monthly bill field "$field" is missing or invalid.');
    }

    final result = value.toDouble();

    if (!result.isFinite) {
      throw StateError('Monthly bill field "$field" is invalid.');
    }

    if (result < 0) {
      throw StateError('Monthly bill field "$field" cannot be negative.');
    }

    return result;
  }

  static double? _readOptionalDouble(JsonMap data, String field) {
    final value = data[field];

    if (value == null || value is! num) {
      return null;
    }

    final result = value.toDouble();
    if (!result.isFinite || result < 0) {
      return null;
    }

    return result;
  }

  static BillingScopeType? _readOptionalScopeType(JsonMap data, String field) {
    final value = data[field];

    if (value is! String) {
      return null;
    }

    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }

    for (final scope in BillingScopeType.values) {
      if (scope.name == normalized) {
        return scope;
      }
    }

    return null;
  }

  static JsonMap? _readOptionalMap(JsonMap data, String field) {
    final value = data[field];

    if (value is JsonMap) {
      return JsonMap.unmodifiable(value);
    }

    if (value is Map) {
      return JsonMap.unmodifiable(
        value.map((key, val) => MapEntry(key.toString(), val)),
      );
    }

    return null;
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

  static DateTime _readRequiredDateTime(JsonMap data, String field) {
    final parsed = _parseDateTime(data[field]);

    if (parsed == null) {
      throw StateError('Monthly bill field "$field" is missing or invalid.');
    }

    return parsed;
  }

  static DateTime _readTimestampWithFallback(
    JsonMap data,
    String field, {
    required DateTime fallback,
  }) {
    final value = data[field];
    if (value == null) {
      return fallback;
    }

    final parsed = _parseDateTime(value);
    if (parsed == null) {
      throw StateError('Monthly bill field "$field" is invalid.');
    }

    return parsed;
  }

  static T _readEnum<T extends Enum>(
    JsonMap data,
    String field,
    List<T> values,
    String label,
  ) {
    final value = data[field];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Monthly bill field "$field" is missing or invalid.');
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
