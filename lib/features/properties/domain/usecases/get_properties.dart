// noinspection SpellCheckingInspection
import '../entities/property.dart';
import '../repositories/property_repository.dart';

class GetProperties {
  final PropertyRepository _repository;

  const GetProperties({required this._repository});

  Future<List<Property>> call(String ownerId) async {
    final normalizedOwnerId = ownerId.trim();

    if (normalizedOwnerId.isEmpty) {
      return const <Property>[];
    }

    return _repository.getPropertiesByOwnerId(normalizedOwnerId);
  }
}
