// noinspection SpellCheckingInspection
import '../entities/unit.dart';
import '../repositories/unit_repository.dart';

class GetUnitsByPropertyId {
  final UnitRepository _repository;

  const GetUnitsByPropertyId(this._repository);

  Future<List<Unit>> call(String propertyId) async {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final units = await _repository.getUnitsByPropertyId(normalizedPropertyId);
    return List<Unit>.unmodifiable(units);
  }
}
