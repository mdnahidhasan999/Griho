// noinspection SpellCheckingInspection
import '../entities/property.dart';
import '../repositories/property_repository.dart';

class UpdateProperty {
  final PropertyRepository _repository;

  const UpdateProperty({required this._repository});

  Future<Property> call(Property property) async {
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

    final normalizedAddress = (property.address ?? '').trim();
    final normalizedDescription = (property.description ?? '').trim();

    final normalizedProperty = property.copyWith(
      id: normalizedId,
      propertyCode: property.propertyCode.trim(),
      ownerId: property.ownerId.trim(),
      name: normalizedName,
      address: normalizedAddress.isEmpty ? null : normalizedAddress,
      clearAddress: normalizedAddress.isEmpty,
      description: normalizedDescription.isEmpty ? null : normalizedDescription,
      clearDescription: normalizedDescription.isEmpty,
    );

    return _repository.updateProperty(normalizedProperty);
  }
}
