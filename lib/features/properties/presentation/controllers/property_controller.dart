// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/create_property_request.dart';
import '../../domain/entities/property.dart';
import '../../domain/usecases/create_property.dart';
import '../../domain/usecases/delete_property.dart';
import '../../domain/usecases/get_property.dart';
import '../../domain/usecases/update_property.dart';
import '../providers/property_provider.dart';
import '../providers/property_usecase_provider.dart';

final propertyControllerProvider =
    NotifierProvider<PropertyController, PropertyControllerState>(
      PropertyController.new,
    );

class PropertyControllerState {
  final bool isLoading;
  final List<Property> properties;
  final Property? selectedProperty;
  final String? errorMessage;

  const PropertyControllerState({
    this.isLoading = false,
    this.properties = const [],
    this.selectedProperty,
    this.errorMessage,
  });

  PropertyControllerState copyWith({
    bool? isLoading,
    List<Property>? properties,
    Property? selectedProperty,
    String? errorMessage,
    bool clearSelectedProperty = false,
    bool clearError = false,
  }) {
    return PropertyControllerState(
      isLoading: isLoading ?? this.isLoading,
      properties: properties ?? this.properties,
      selectedProperty: clearSelectedProperty
          ? null
          : selectedProperty ?? this.selectedProperty,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    return other is PropertyControllerState &&
        other.isLoading == isLoading &&
        _listEquals(other.properties, properties) &&
        other.selectedProperty == selectedProperty &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
    isLoading,
    Object.hashAll(properties),
    selectedProperty,
    errorMessage,
  );

  @override
  String toString() {
    return 'PropertyControllerState('
        'isLoading: $isLoading, '
        'propertiesCount: ${properties.length}, '
        'selectedPropertyId: ${selectedProperty?.id}, '
        'errorMessage: $errorMessage'
        ')';
  }

  static bool _listEquals(List<Property> a, List<Property> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

class PropertyController extends Notifier<PropertyControllerState> {
  int _lifecycleVersion = 0;
  bool _isDisposed = false;

  CreateProperty get _createProperty => ref.read(createPropertyProvider);
  GetProperty get _getProperty => ref.read(getPropertyProvider);
  UpdateProperty get _updateProperty => ref.read(updatePropertyProvider);
  DeleteProperty get _deleteProperty => ref.read(deletePropertyProvider);

  bool _canUpdateState(int opVersion) =>
      !_isDisposed && _lifecycleVersion == opVersion;

  String get currentOwnerId {
    final currentUserService = ref.read(currentUserServiceProvider);
    return currentUserService.requiredUid.trim();
  }

  @override
  PropertyControllerState build() {
    _isDisposed = false;
    final currentVersion = ++_lifecycleVersion;
    ref.onDispose(() {
      if (_lifecycleVersion == currentVersion) {
        _isDisposed = true;
      }
    });

    return const PropertyControllerState();
  }

  Future<Property?> loadProperty({required String propertyId}) async {
    final opVersion = _lifecycleVersion;
    final normalizedPropertyId = propertyId.trim();

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final property = await _getProperty(normalizedPropertyId);

      if (!_canUpdateState(opVersion)) {
        return property;
      }

      state = state.copyWith(
        isLoading: false,
        selectedProperty: property,
        clearSelectedProperty: property == null,
      );

      return property;
    } catch (error) {
      if (_canUpdateState(opVersion)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: error.toString(),
        );
      }

      return null;
    }
  }

  Future<Property?> createProperty({
    required CreatePropertyRequest request,
  }) async {
    final opVersion = _lifecycleVersion;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final createdProperty = await _createProperty(request);

      if (!_canUpdateState(opVersion)) {
        return createdProperty;
      }

      final updatedProperties = [
        createdProperty,
        ...state.properties.where((item) => item.id != createdProperty.id),
      ];

      state = state.copyWith(
        isLoading: false,
        properties: updatedProperties,
        selectedProperty: createdProperty,
      );

      return createdProperty;
    } catch (error) {
      if (_canUpdateState(opVersion)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: error.toString(),
        );
      }

      return null;
    }
  }

  Future<Property?> updateProperty({required Property property}) async {
    final opVersion = _lifecycleVersion;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final updatedProperty = await _updateProperty(property);

      if (!_canUpdateState(opVersion)) {
        return updatedProperty;
      }

      final updatedProperties = state.properties.map((item) {
        if (item.id == updatedProperty.id) {
          return updatedProperty;
        }

        return item;
      }).toList();

      state = state.copyWith(
        isLoading: false,
        properties: updatedProperties,
        selectedProperty: updatedProperty,
      );

      return updatedProperty;
    } catch (error) {
      if (_canUpdateState(opVersion)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: error.toString(),
        );
      }

      return null;
    }
  }

  Future<bool> deleteProperty({required String propertyId}) async {
    final opVersion = _lifecycleVersion;
    final normalizedPropertyId = propertyId.trim();

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _deleteProperty(normalizedPropertyId);

      if (!_canUpdateState(opVersion)) {
        return true;
      }

      final remainingProperties = state.properties
          .where((property) => property.id != normalizedPropertyId)
          .toList();

      state = state.copyWith(
        isLoading: false,
        properties: remainingProperties,
        clearSelectedProperty:
            state.selectedProperty?.id == normalizedPropertyId,
      );

      return true;
    } catch (error) {
      if (_canUpdateState(opVersion)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: error.toString(),
        );
      }

      return false;
    }
  }

  void clearError() {
    if (state.errorMessage == null) {
      return;
    }
    state = state.copyWith(clearError: true);
  }

  void clearSelectedProperty() {
    if (state.selectedProperty == null) {
      return;
    }
    state = state.copyWith(clearSelectedProperty: true);
  }
}
