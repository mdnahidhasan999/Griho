// noinspection SpellCheckingInspection
import '../../../../core/services/current_user_service.dart';
import '../../domain/entities/create_property_request.dart';
import '../../domain/entities/property.dart';
import '../../domain/repositories/property_repository.dart';
import '../datasources/property_datasource.dart';
import '../models/property_model.dart';

class PropertyRepositoryImpl implements PropertyRepository {
  final PropertyDataSource _dataSource;
  final CurrentUserService _currentUserService;

  const PropertyRepositoryImpl({
    required this._dataSource,
    required this._currentUserService,
  });

  @override
  Future<Property?> getPropertyById(String propertyId) async {
    final normalizedId = propertyId.trim();
    if (normalizedId.isEmpty) {
      return null;
    }

    return _dataSource.getPropertyById(normalizedId);
  }

  @override
  Future<List<Property>> getPropertiesByOwnerId(String ownerId) async {
    final normalizedOwnerId = ownerId.trim();
    if (normalizedOwnerId.isEmpty) {
      return const <Property>[];
    }

    final models = await _dataSource.getPropertiesByOwnerId(normalizedOwnerId);
    return List<Property>.from(models);
  }

  @override
  Future<Property> createProperty(CreatePropertyRequest request) async {
    final ownerId = _currentUserService.requiredUid.trim();
    if (ownerId.isEmpty) {
      throw StateError('Authenticated user ID is missing.');
    }

    final normalizedAddress = request.address?.trim();
    final normalizedDescription = request.description?.trim();

    return _dataSource.createProperty(
      ownerId: ownerId,
      name: request.name.trim(),
      address: (normalizedAddress == null || normalizedAddress.isEmpty)
          ? null
          : normalizedAddress,
      description:
          (normalizedDescription == null || normalizedDescription.isEmpty)
          ? null
          : normalizedDescription,
      type: request.type,
      numberOfFloors: request.numberOfFloors,
    );
  }

  @override
  Future<Property> updateProperty(Property property) async {
    if (property.id.trim().isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final model = property is PropertyModel
        ? property
        : PropertyModel.fromEntity(property);

    return _dataSource.updateProperty(model);
  }

  @override
  Future<void> deleteProperty(String propertyId) async {
    final normalizedId = propertyId.trim();
    if (normalizedId.isEmpty) {
      return;
    }

    await _dataSource.deleteProperty(normalizedId);
  }
}
