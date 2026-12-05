// noinspection SpellCheckingInspection
import '../../../rents/domain/entities/monthly_rent.dart';
import 'billing_rule.dart';
import 'monthly_bill.dart';

enum PayableBillCollection { monthlyBills, monthlyRents }

class TenantPayableBill {
  static const double _amountTolerance = 0.001;

  final String id;
  final String ownerId;
  final String propertyId;
  final String unitId;
  final String tenantId;
  final String tenantUserId;

  final String title;
  final MonthlyBillType billType;
  final BillingValueType valueType;
  final double amount;
  final double paidAmount;
  final String status;

  final DateTime billingPeriodStart;
  final DateTime billingPeriodEnd;
  final DateTime dueDate;

  final PayableBillCollection collection;

  const TenantPayableBill({
    required this.id,
    required this.ownerId,
    required this.propertyId,
    required this.unitId,
    required this.tenantId,
    required this.tenantUserId,
    required this.title,
    this.billType = MonthlyBillType.other,
    this.valueType = BillingValueType.fixed,
    required this.amount,
    required this.paidAmount,
    required this.status,
    required this.billingPeriodStart,
    DateTime? billingPeriodEnd,
    required this.dueDate,
    required this.collection,
  }) : billingPeriodEnd = billingPeriodEnd ?? billingPeriodStart;

  String get _normalizedStatus => status.trim();

  /// Unique composite key across collections (`monthlyRents` and `monthlyBills`).
  String get uniqueKey => '${collection.name}_$id';

  bool get isCancelled => _normalizedStatus == 'cancelled';

  double get remainingAmount {
    if (isCancelled || _normalizedStatus == 'paid') {
      return 0.0;
    }

    final remaining = amount - paidAmount;
    if (!remaining.isFinite || remaining <= _amountTolerance) {
      return 0.0;
    }

    return remaining;
  }

  bool get isPayable =>
      !isCancelled && _normalizedStatus != 'paid' && remainingAmount > 0;

  bool get isPaid =>
      !isCancelled && (_normalizedStatus == 'paid' || remainingAmount <= 0);

  bool get isPartiallyPaid {
    if (isCancelled || isPaid) {
      return false;
    }

    return _normalizedStatus == 'partiallyPaid' ||
        (paidAmount.isFinite &&
            paidAmount > _amountTolerance &&
            remainingAmount > 0);
  }

  bool isOverdueAt(DateTime referenceDate) {
    if (!isPayable) return false;
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final deadline = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return today.isAfter(deadline);
  }

  bool get isOverdue => isOverdueAt(DateTime.now());

  String get effectiveStatus {
    if (isCancelled) return 'cancelled';
    if (isPaid) return 'paid';
    if (isOverdue) return 'overdue';
    if (isPartiallyPaid) return 'partiallyPaid';
    return 'unpaid';
  }

  factory TenantPayableBill.fromMonthlyBill(MonthlyBill bill) {
    final isRentDoc =
        bill.billCollection == 'monthlyRents' ||
        bill.type == MonthlyBillType.rent;

    final customTitle = bill.title?.trim();
    final resolvedTitle = (customTitle != null && customTitle.isNotEmpty)
        ? customTitle
        : _billTypeTitle(bill.type);

    return TenantPayableBill(
      id: bill.id,
      ownerId: bill.ownerId,
      propertyId: bill.propertyId,
      unitId: bill.unitId,
      tenantId: bill.tenantId,
      tenantUserId: bill.tenantUserId ?? '',
      title: resolvedTitle,
      billType: bill.type,
      valueType: bill.valueType,
      amount: bill.amount,
      paidAmount: bill.paidAmount,
      status: bill.status.name,
      billingPeriodStart: bill.billingPeriodStart,
      billingPeriodEnd: bill.billingPeriodEnd,
      dueDate: bill.dueDate,
      collection: isRentDoc
          ? PayableBillCollection.monthlyRents
          : PayableBillCollection.monthlyBills,
    );
  }

  factory TenantPayableBill.fromMonthlyRent(MonthlyRent rent) {
    final title = rent.isProrated
        ? 'House rent (${rent.chargeableDays}/${rent.daysInBillingPeriod} days)'
        : 'House rent';

    return TenantPayableBill(
      id: rent.id,
      ownerId: rent.ownerId,
      propertyId: rent.propertyId,
      unitId: rent.unitId,
      tenantId: rent.tenantId,
      tenantUserId: rent.tenantUserId ?? '',
      title: title,
      billType: MonthlyBillType.rent,
      valueType: BillingValueType.fixed,
      amount: rent.amount,
      paidAmount: rent.paidAmount,
      status: rent.status.name,
      billingPeriodStart: rent.billingPeriodStart,
      billingPeriodEnd: rent.billingPeriodEnd,
      dueDate: rent.dueDate,
      collection: PayableBillCollection.monthlyRents,
    );
  }

  TenantPayableBill copyWith({
    String? id,
    String? ownerId,
    String? propertyId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    String? title,
    MonthlyBillType? billType,
    BillingValueType? valueType,
    double? amount,
    double? paidAmount,
    String? status,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
    PayableBillCollection? collection,
  }) {
    return TenantPayableBill(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      unitId: unitId ?? this.unitId,
      tenantId: tenantId ?? this.tenantId,
      tenantUserId: tenantUserId ?? this.tenantUserId,
      title: title ?? this.title,
      billType: billType ?? this.billType,
      valueType: valueType ?? this.valueType,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      status: status ?? this.status,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      dueDate: dueDate ?? this.dueDate,
      collection: collection ?? this.collection,
    );
  }

  static String _billTypeTitle(MonthlyBillType type) => switch (type) {
    MonthlyBillType.rent => 'House rent',
    MonthlyBillType.water => 'Water bill',
    MonthlyBillType.gas => 'Gas bill',
    MonthlyBillType.garbage => 'Garbage bill',
    MonthlyBillType.serviceCharge => 'Service charge',
    MonthlyBillType.electricity => 'Electricity bill',
    MonthlyBillType.other => 'Other bill',
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is TenantPayableBill &&
        other.id == id &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.unitId == unitId &&
        other.tenantId == tenantId &&
        other.tenantUserId == tenantUserId &&
        other.title == title &&
        other.billType == billType &&
        other.valueType == valueType &&
        other.amount == amount &&
        other.paidAmount == paidAmount &&
        other.status == status &&
        other.billingPeriodStart == billingPeriodStart &&
        other.billingPeriodEnd == billingPeriodEnd &&
        other.dueDate == dueDate &&
        other.collection == collection;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    ownerId,
    propertyId,
    unitId,
    tenantId,
    tenantUserId,
    title,
    billType,
    valueType,
    amount,
    paidAmount,
    status,
    billingPeriodStart,
    billingPeriodEnd,
    dueDate,
    collection,
  ]);

  @override
  String toString() {
    return 'TenantPayableBill('
        'uniqueKey: $uniqueKey, '
        'title: $title, '
        'billType: ${billType.name}, '
        'amount: $amount, '
        'paidAmount: $paidAmount, '
        'status: $status'
        ')';
  }
}

/// Represents a grouped monthly invoice containing both Rent and Utility Bills
/// for a specific billing month (used in Expandable Monthly Invoices).
class TenantMonthlyInvoiceGroup {
  static const double _amountTolerance = 0.001;

  final DateTime billingPeriodStart;
  final List<TenantPayableBill> items;

  const TenantMonthlyInvoiceGroup({
    required this.billingPeriodStart,
    required this.items,
  });

  List<TenantPayableBill> get activeItems =>
      items.where((item) => !item.isCancelled).toList();

  double get totalAmount => items.fold(
    0.0,
    (sum, item) => item.isCancelled ? sum : sum + item.amount,
  );

  double get totalPaidAmount => items.fold(
    0.0,
    (sum, item) => item.isCancelled ? sum : sum + item.paidAmount,
  );

  double get totalRemainingAmount {
    final total = items.fold(
      0.0,
      (sum, item) => item.isCancelled ? sum : sum + item.remainingAmount,
    );
    return total <= _amountTolerance ? 0.0 : total;
  }

  List<TenantPayableBill> get payableItems =>
      items.where((item) => item.isPayable).toList();

  bool get isAllCancelled =>
      items.isNotEmpty && items.every((item) => item.isCancelled);

  bool get isFullyPaid => activeItems.isNotEmpty && payableItems.isEmpty;

  bool get hasOverdue => items.any((item) => item.isOverdue);

  String get groupStatus {
    if (isAllCancelled) return 'cancelled';
    if (isFullyPaid) return 'paid';
    if (hasOverdue) return 'overdue';
    if (totalPaidAmount > _amountTolerance &&
        totalRemainingAmount > _amountTolerance) {
      return 'partiallyPaid';
    }
    return 'unpaid';
  }

  TenantMonthlyInvoiceGroup copyWith({
    DateTime? billingPeriodStart,
    List<TenantPayableBill>? items,
  }) {
    return TenantMonthlyInvoiceGroup(
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      items: items ?? this.items,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is TenantMonthlyInvoiceGroup &&
        other.billingPeriodStart == billingPeriodStart &&
        _listEquals(other.items, items);
  }

  @override
  int get hashCode => Object.hash(billingPeriodStart, Object.hashAll(items));

  @override
  String toString() {
    return 'TenantMonthlyInvoiceGroup('
        'billingPeriodStart: ${billingPeriodStart.toIso8601String()}, '
        'items: ${items.length}, '
        'groupStatus: $groupStatus'
        ')';
  }

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
