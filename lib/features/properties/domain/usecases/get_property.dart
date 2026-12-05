// noinspection SpellCheckingInspection
import '../entities/property.dart';
import '../repositories/property_repository.dart';

class GetProperty {
  final PropertyRepository _repository;

  const GetProperty({required this._repository});

  Future<Property?> call(String propertyId) async {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      return null;
    }

    return _repository.getPropertyById(normalizedPropertyId);
  }
}
