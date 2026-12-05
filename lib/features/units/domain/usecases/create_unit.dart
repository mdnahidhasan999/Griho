// noinspection SpellCheckingInspection
import '../entities/create_unit_request.dart';
import '../entities/unit.dart';
import '../repositories/unit_repository.dart';

class CreateUnit {
  final UnitRepository _repository;

  const CreateUnit(this._repository);

  Future<Unit> call(CreateUnitRequest request) async {
    final propertyId = request.propertyId.trim();
    final unitNumber = request.unitNumber.trim();
    final trimmedName = request.name?.trim();

    if (propertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    if (request.floorNumber < 1) {
      throw ArgumentError('Floor number must be at least 1.');
    }

    if (unitNumber.isEmpty) {
      throw ArgumentError('Unit number cannot be empty.');
    }

    final normalizedRequest = request.copyWith(
      propertyId: propertyId,
      unitNumber: unitNumber,
      name: (trimmedName == null || trimmedName.isEmpty) ? null : trimmedName,
    );

    return _repository.createUnit(normalizedRequest);
  }
}
