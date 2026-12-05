// noinspection SpellCheckingInspection
import 'property.dart';

class CreatePropertyRequest {
  final String name;
  final String? address;
  final String? description;
  final PropertyType type;
  final int numberOfFloors;

  const CreatePropertyRequest({
    required this.name,
    this.address,
    this.description,
    required this.type,
    required this.numberOfFloors,
  });

  CreatePropertyRequest normalized() {
    final trimmedAddress = address?.trim();
    final trimmedDescription = description?.trim();

    return CreatePropertyRequest(
      name: name.trim(),
      address: (trimmedAddress == null || trimmedAddress.isEmpty)
          ? null
          : trimmedAddress,
      description: (trimmedDescription == null || trimmedDescription.isEmpty)
          ? null
          : trimmedDescription,
      type: type,
      numberOfFloors: numberOfFloors,
    );
  }

  CreatePropertyRequest copyWith({
    String? name,
    String? address,
    bool clearAddress = false,
    String? description,
    bool clearDescription = false,
    PropertyType? type,
    int? numberOfFloors,
  }) {
    return CreatePropertyRequest(
      name: name ?? this.name,
      address: clearAddress ? null : (address ?? this.address),
      description: clearDescription ? null : (description ?? this.description),
      type: type ?? this.type,
      numberOfFloors: numberOfFloors ?? this.numberOfFloors,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    return other is CreatePropertyRequest &&
        other.name == name &&
        other.address == address &&
        other.description == description &&
        other.type == type &&
        other.numberOfFloors == numberOfFloors;
  }

  @override
  int get hashCode =>
      Object.hash(name, address, description, type, numberOfFloors);

  @override
  String toString() {
    return 'CreatePropertyRequest('
        'name: $name, '
        'address: $address, '
        'description: $description, '
        'type: ${type.name}, '
        'numberOfFloors: $numberOfFloors'
        ')';
  }
}
