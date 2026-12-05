// noinspection SpellCheckingInspection
import '../entities/unit.dart';
import '../repositories/unit_repository.dart';

class UpdateUnit {
  final UnitRepository _repository;

  const UpdateUnit(this._repository);

  Future<Unit> call(Unit unit) async {
    final unitId = unit.id.trim();
    final propertyId = unit.propertyId.trim();
    final unitNumber = unit.unitNumber.trim();
    final trimmedName = unit.name?.trim();

    if (unitId.isEmpty) {
      throw ArgumentError('Unit ID cannot be empty.');
    }

    if (propertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (unit.floorNumber < 1) {
      throw ArgumentError('Floor number must be at least 1.');
    }

    if (unitNumber.isEmpty) {
      throw ArgumentError('Unit number cannot be empty.');
    }

    final normalizedUnit = unit.copyWith(
      id: unitId,
      propertyId: propertyId,
      unitNumber: unitNumber,
      name: (trimmedName == null || trimmedName.isEmpty) ? null : trimmedName,
    );

    return _repository.updateUnit(normalizedUnit);
  }
}
