// noinspection SpellCheckingInspection
import '../entities/create_property_request.dart';
import '../entities/property.dart';
import '../repositories/property_repository.dart';

class CreateProperty {
  final PropertyRepository _repository;

  const CreateProperty({required this._repository});

  Future<Property> call(CreatePropertyRequest request) async {
    final normalized = request.normalized();

    if (normalized.name.isEmpty) {
      throw ArgumentError('Property name cannot be empty.');
    }

    if (normalized.numberOfFloors < 1) {
      throw ArgumentError('Number of floors must be at least 1.');
    }

    return _repository.createProperty(normalized);
  }
}
