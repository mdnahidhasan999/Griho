// noinspection SpellCheckingInspection
import 'package:flutter/foundation.dart';

@immutable
class CreateUnitRequest {
  final String propertyId;
  final int floorNumber;
  final String unitNumber;
  final String? name;

  const CreateUnitRequest({
    required this.propertyId,
    required this.floorNumber,
    required this.unitNumber,
    this.name,
  });

  CreateUnitRequest copyWith({
    String? propertyId,
    int? floorNumber,
    String? unitNumber,
    String? name,
  }) {
    return CreateUnitRequest(
      propertyId: propertyId ?? this.propertyId,
      floorNumber: floorNumber ?? this.floorNumber,
      unitNumber: unitNumber ?? this.unitNumber,
      name: name ?? this.name,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CreateUnitRequest &&
        other.propertyId == propertyId &&
        other.floorNumber == floorNumber &&
        other.unitNumber == unitNumber &&
        other.name == name;
  }

  @override
  int get hashCode => Object.hash(propertyId, floorNumber, unitNumber, name);

  @override
  String toString() =>
      'CreateUnitRequest(propertyId: $propertyId, floorNumber: $floorNumber, '
      'unitNumber: $unitNumber, name: $name)';
}
