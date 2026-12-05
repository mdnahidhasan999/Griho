// noinspection SpellCheckingInspection
import '../entities/property.dart';
import '../repositories/property_repository.dart';

class UpdatePropertyStatus {
  final PropertyRepository _repository;

  const UpdatePropertyStatus(this._repository);

  Future<Property> call({
    required Property property,
    required PropertyStatus status,
  }) async {
    final normalizedId = property.id.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final normalizedName = property.name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('Property name cannot be empty.');
    }

    if (property.numberOfFloors < 1) {
      throw ArgumentError('Number of floors must be at least 1.');
    }

    if (property.status == status) {
      return property;
    }

    final updatedProperty = property.copyWith(
      id: normalizedId,
      name: normalizedName,
      status: status,
      updatedAt: DateTime.now(),
    );

    return _repository.updateProperty(updatedProperty);
  }
}
