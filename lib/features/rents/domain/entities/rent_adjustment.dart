enum RentAdjustmentType { increase, decrease }

class RentAdjustment {
  final RentAdjustmentType type;
  final double amount;

  const RentAdjustment({required this.type, required this.amount});

  double applyTo(double currentRent) {
    if (!currentRent.isFinite || currentRent <= 0) {
      throw ArgumentError('Current rent must be greater than zero.');
    }
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Rent adjustment amount must be greater than zero.');
    }

    final newRent = type == RentAdjustmentType.increase
        ? currentRent + amount
        : currentRent - amount;

    if (!newRent.isFinite || newRent <= 0) {
      throw ArgumentError('Rent cannot be reduced to zero or below.');
    }

    return newRent;
  }

  RentAdjustment copyWith({RentAdjustmentType? type, double? amount}) {
    return RentAdjustment(
      type: type ?? this.type,
      amount: amount ?? this.amount,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is RentAdjustment &&
        other.type == type &&
        other.amount == amount;
  }

  @override
  int get hashCode => Object.hash(type, amount);
}
