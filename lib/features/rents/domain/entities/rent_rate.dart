enum RentRateSource { initial, property, floor, unit }

class RentRate {
  final String id;
  final String ownerId;
  final String propertyId;
  final String unitId;

  /// Rent amount applicable to this unit.
  final double amount;

  /// Start of this rent-rate period.
  ///
  /// Rent rate is applicable from this date.
  final DateTime effectiveFrom;

  /// End of this rent-rate period.
  ///
  /// null means this is currently open-ended.
  ///
  /// Rent period follows:
  /// [effectiveFrom, effectiveTo)
  final DateTime? effectiveTo;

  final RentRateSource source;

  /// Previous rent rate of this unit.
  final String? previousRentRateId;

  /// Next rent rate of this unit.
  final String? nextRentRateId;

  final DateTime createdAt;
  final DateTime updatedAt;

  const RentRate({
    required this.id,
    required this.ownerId,
    required this.propertyId,
    required this.unitId,
    required this.amount,
    required this.effectiveFrom,
    this.effectiveTo,
    required this.source,
    this.previousRentRateId,
    this.nextRentRateId,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Returns true when this rent rate applies at [dateTime].
  bool isApplicableAt(DateTime dateTime) {
    if (dateTime.isBefore(effectiveFrom)) {
      return false;
    }

    if (effectiveTo != null && !dateTime.isBefore(effectiveTo!)) {
      return false;
    }

    return true;
  }

  /// Whether this rent rate has no end date.
  bool get isOpenEnded => effectiveTo == null;

  RentRate copyWith({
    String? id,
    String? ownerId,
    String? propertyId,
    String? unitId,
    double? amount,
    DateTime? effectiveFrom,
    DateTime? effectiveTo,
    RentRateSource? source,
    String? previousRentRateId,
    String? nextRentRateId,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearEffectiveTo = false,
    bool clearPreviousRentRateId = false,
    bool clearNextRentRateId = false,
  }) {
    return RentRate(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      propertyId: propertyId ?? this.propertyId,
      unitId: unitId ?? this.unitId,
      amount: amount ?? this.amount,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveTo: clearEffectiveTo ? null : (effectiveTo ?? this.effectiveTo),
      source: source ?? this.source,
      previousRentRateId: clearPreviousRentRateId
          ? null
          : (previousRentRateId ?? this.previousRentRateId),
      nextRentRateId: clearNextRentRateId
          ? null
          : (nextRentRateId ?? this.nextRentRateId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is RentRate &&
        other.id == id &&
        other.ownerId == ownerId &&
        other.propertyId == propertyId &&
        other.unitId == unitId &&
        other.amount == amount &&
        other.effectiveFrom == effectiveFrom &&
        other.effectiveTo == effectiveTo &&
        other.source == source &&
        other.previousRentRateId == previousRentRateId &&
        other.nextRentRateId == nextRentRateId &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    propertyId,
    unitId,
    amount,
    effectiveFrom,
    effectiveTo,
    source,
    previousRentRateId,
    nextRentRateId,
    createdAt,
    updatedAt,
  );
}
