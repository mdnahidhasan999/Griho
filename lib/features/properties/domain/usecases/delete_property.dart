// noinspection SpellCheckingInspection
import '../repositories/property_repository.dart';

class DeleteProperty {
  final PropertyRepository _repository;

  const DeleteProperty({required this._repository});

  Future<void> call(String propertyId) async {
    final normalizedPropertyId = propertyId.trim();

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    await _repository.deleteProperty(normalizedPropertyId);
  }
}
