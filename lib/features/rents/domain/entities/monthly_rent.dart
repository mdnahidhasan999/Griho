enum MonthlyRentStatus { unpaid, partiallyPaid, paid, overdue, cancelled }

class MonthlyRent {
  final String id;

  final String ownerId;
  final String propertyId;
  final String unitId;
  final String tenantId;
  final String? tenantUserId;

  /// The rent rate used for this billing segment.
  ///
  /// This is a historical reference and must not change later.
  final String rentRateId;

  /// Monthly contractual rent amount from the applicable rent rate.
  final double monthlyRate;

  /// Final rent amount charged for this billing segment.
  final double amount;

  /// Total amount already paid against this rent segment.
  final double paidAmount;

  /// Number of calendar days covered by this rent charge.
  final int chargeableDays;

  /// Total number of calendar days in the billing month.
  final int daysInBillingPeriod;

  /// Proration factor used to calculate [amount].
  final double prorationFactor;

  /// First day of the billing month.
  final DateTime billingPeriodStart;

  /// Last day of the billing month.
  final DateTime billingPeriodEnd;

  /// Actual start date covered by this rent charge.
  final DateTime chargePeriodStart;

  /// Actual end date covered by this rent charge.
  final DateTime chargePeriodEnd;

  /// Rent payment due date.
  final DateTime dueDate;

  final MonthlyRentStatus status;

  final DateTime createdAt;
  final DateTime updatedAt;

  const MonthlyRent({
    required this.id,
    required this.ownerId,
    required this.propertyId,
    required this.unitId,
    required this.tenantId,
    this.tenantUserId,
    required this.rentRateId,
    required this.monthlyRate,
    required this.amount,
    this.paidAmount = 0,
    required this.chargeableDays,
    required this.daysInBillingPeriod,
    required this.prorationFactor,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.chargePeriodStart,
    required this.chargePeriodEnd,
    required this.dueDate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isProrated => chargeableDays != daysInBillingPeriod;

  bool get isFullMonth => chargeableDays == daysInBillingPeriod;

  /// Remaining amount that the tenant still needs to pay.
  double get remainingAmount {
    final remaining = amount - paidAmount;

    if (remaining <= 0) {
      return 0;
    }

    return remaining;
  }

  /// Whether the rent has passed its payment deadline
  /// and still has an outstanding balance.
  bool get isOverdue {
    if (remainingAmount <= 0 ||
        status == MonthlyRentStatus.paid ||
        status == MonthlyRentStatus.cancelled) {
      return false;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deadline = DateTime(dueDate.year, dueDate.month, dueDate.day);

    return today.isAfter(deadline);
  }

  /// Returns the effective status without modifying
  /// the original Firestore status.
  MonthlyRentStatus get effectiveStatus {
    if (status == MonthlyRentStatus.paid ||
        status == MonthlyRentStatus.cancelled) {
      return status;
    }

    if (isOverdue) {
      return MonthlyRentStatus.overdue;
    }

    return status;
  }

  MonthlyRent copyWith({
    String? id,
    String? ownerId,
    String? propertyId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    String? rentRateId,
    double? monthlyRate,
    double? amount,
    double? paidAmount,
    int? chargeableDays,
    int? daysInBillingPeriod,
    double? prorationFactor,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? chargePeriodStart,
    DateTime? chargePeriodEnd,
    DateTime? dueDate,
    MonthlyRentStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearTenantUserId = false,
  }) {
    return MonthlyRent(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      unitId: unitId ?? this.unitId,
      tenantId: tenantId ?? this.tenantId,
      tenantUserId: clearTenantUserId
          ? null
          : (tenantUserId ?? this.tenantUserId),
      rentRateId: rentRateId ?? this.rentRateId,
      monthlyRate: monthlyRate ?? this.monthlyRate,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      chargeableDays: chargeableDays ?? this.chargeableDays,
      daysInBillingPeriod: daysInBillingPeriod ?? this.daysInBillingPeriod,
      prorationFactor: prorationFactor ?? this.prorationFactor,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      chargePeriodStart: chargePeriodStart ?? this.chargePeriodStart,
      chargePeriodEnd: chargePeriodEnd ?? this.chargePeriodEnd,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is MonthlyRent &&
        other.id == id &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.unitId == unitId &&
        other.tenantId == tenantId &&
        other.tenantUserId == tenantUserId &&
        other.rentRateId == rentRateId &&
        other.monthlyRate == monthlyRate &&
        other.amount == amount &&
        other.paidAmount == paidAmount &&
        other.chargeableDays == chargeableDays &&
        other.daysInBillingPeriod == daysInBillingPeriod &&
        other.prorationFactor == prorationFactor &&
        other.billingPeriodStart == billingPeriodStart &&
        other.billingPeriodEnd == billingPeriodEnd &&
        other.chargePeriodStart == chargePeriodStart &&
        other.chargePeriodEnd == chargePeriodEnd &&
        other.dueDate == dueDate &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    ownerId,
    propertyId,
    unitId,
    tenantId,
    tenantUserId,
    rentRateId,
    monthlyRate,
    amount,
    paidAmount,
    chargeableDays,
    daysInBillingPeriod,
    prorationFactor,
    billingPeriodStart,
    billingPeriodEnd,
    chargePeriodStart,
    chargePeriodEnd,
    dueDate,
    status,
    createdAt,
    updatedAt,
  ]);
}
