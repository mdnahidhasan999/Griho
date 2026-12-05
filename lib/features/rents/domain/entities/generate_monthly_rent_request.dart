class GenerateMonthlyRentRequest {
  final String ownerId;
  final String propertyId;
  final String unitId;
  final String tenantId;
  final String? tenantUserId;

  final DateTime billingPeriodStart;
  final DateTime billingPeriodEnd;
  final DateTime dueDate;

  final DateTime tenancyStart;
  final DateTime? tenancyEnd;

  const GenerateMonthlyRentRequest({
    required this.ownerId,
    required this.propertyId,
    required this.unitId,
    required this.tenantId,
    this.tenantUserId,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.dueDate,
    required this.tenancyStart,
    this.tenancyEnd,
  });

  GenerateMonthlyRentRequest copyWith({
    String? ownerId,
    String? propertyId,
    String? unitId,
    String? tenantId,
    String? tenantUserId,
    DateTime? billingPeriodStart,
    DateTime? billingPeriodEnd,
    DateTime? dueDate,
    DateTime? tenancyStart,
    DateTime? tenancyEnd,
  }) {
    return GenerateMonthlyRentRequest(
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      unitId: unitId ?? this.unitId,
      tenantId: tenantId ?? this.tenantId,
      tenantUserId: tenantUserId ?? this.tenantUserId,
      billingPeriodStart: billingPeriodStart ?? this.billingPeriodStart,
      billingPeriodEnd: billingPeriodEnd ?? this.billingPeriodEnd,
      dueDate: dueDate ?? this.dueDate,
      tenancyStart: tenancyStart ?? this.tenancyStart,
      tenancyEnd: tenancyEnd ?? this.tenancyEnd,
    );
  }
}
