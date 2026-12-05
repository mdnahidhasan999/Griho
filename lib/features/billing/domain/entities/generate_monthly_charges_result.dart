// noinspection SpellCheckingInspection
import '../../../rents/domain/entities/monthly_rent.dart';
import 'monthly_bill.dart';

class GenerateMonthlyChargesResult {
  final List<MonthlyRent> generatedRents;
  final List<MonthlyBill> generatedBills;

  const GenerateMonthlyChargesResult({
    required this.generatedRents,
    required this.generatedBills,
  });

  static const empty = GenerateMonthlyChargesResult(
    generatedRents: [],
    generatedBills: [],
  );

  int get totalGenerated => generatedRents.length + generatedBills.length;

  bool get isEmpty => generatedRents.isEmpty && generatedBills.isEmpty;

  bool get isNotEmpty => !isEmpty;

  GenerateMonthlyChargesResult copyWith({
    List<MonthlyRent>? generatedRents,
    List<MonthlyBill>? generatedBills,
  }) {
    return GenerateMonthlyChargesResult(
      generatedRents: generatedRents ?? this.generatedRents,
      generatedBills: generatedBills ?? this.generatedBills,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is GenerateMonthlyChargesResult &&
        _listEquals(other.generatedRents, generatedRents) &&
        _listEquals(other.generatedBills, generatedBills);
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(generatedRents),
    Object.hashAll(generatedBills),
  );

  @override
  String toString() {
    return 'GenerateMonthlyChargesResult('
        'generatedRents: ${generatedRents.length}, '
        'generatedBills: ${generatedBills.length}, '
        'totalGenerated: $totalGenerated'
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
