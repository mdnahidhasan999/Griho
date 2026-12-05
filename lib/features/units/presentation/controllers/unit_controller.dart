// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/create_unit_request.dart';
import '../../domain/entities/unit.dart';
import '../../domain/usecases/assign_tenant_user.dart';
import '../../domain/usecases/create_unit.dart';
import '../../domain/usecases/delete_unit.dart';
import '../../domain/usecases/get_unit.dart';
import '../../domain/usecases/get_units_by_property_id.dart';
import '../../domain/usecases/remove_tenant_user.dart';
import '../../domain/usecases/update_unit.dart';
import '../providers/unit_usecase_provider.dart';

final unitControllerProvider =
    NotifierProvider<UnitController, UnitControllerState>(UnitController.new);

class UnitControllerState {
  final bool isLoading;
  final List<Unit> units;
  final Unit? selectedUnit;
  final String? errorMessage;

  const UnitControllerState({
    this.isLoading = false,
    this.units = const <Unit>[],
    this.selectedUnit,
    this.errorMessage,
  });

  UnitControllerState copyWith({
    bool? isLoading,
    List<Unit>? units,
    Unit? selectedUnit,
    String? errorMessage,
    bool clearSelectedUnit = false,
    bool clearError = false,
  }) {
    final nextUnits = units ?? this.units;

    return UnitControllerState(
      isLoading: isLoading ?? this.isLoading,
      units: List<Unit>.unmodifiable(nextUnits),
      selectedUnit: clearSelectedUnit
          ? null
          : (selectedUnit ?? this.selectedUnit),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class UnitController extends Notifier<UnitControllerState> {
  late final CreateUnit _createUnit;
  late final GetUnit _getUnit;
  late final GetUnitsByPropertyId _getUnitsByPropertyId;
  late final UpdateUnit _updateUnit;
  late final DeleteUnit _deleteUnit;
  late final AssignTenantUser _assignTenantUser;
  late final RemoveTenantUser _removeTenantUser;

  @override
  UnitControllerState build() {
    _createUnit = ref.read(createUnitProvider);
    _getUnit = ref.read(getUnitProvider);
    _getUnitsByPropertyId = ref.read(getUnitsByPropertyIdProvider);
    _updateUnit = ref.read(updateUnitProvider);
    _deleteUnit = ref.read(deleteUnitProvider);
    _assignTenantUser = ref.read(assignTenantUserProvider);
    _removeTenantUser = ref.read(removeTenantUserProvider);

    return const UnitControllerState();
  }

  String _formatError(Object error) {
    if (error is ArgumentError && error.message != null) {
      return error.message.toString();
    }
    return error.toString();
  }

  Future<void> loadUnits({required String propertyId}) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final units = await _getUnitsByPropertyId(propertyId);
      state = state.copyWith(isLoading: false, units: units);
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
    }
  }

  Future<void> loadUnit({required String unitId}) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final unit = await _getUnit(unitId);

      if (unit == null) {
        state = state.copyWith(isLoading: false, clearSelectedUnit: true);
        return;
      }

      state = state.copyWith(isLoading: false, selectedUnit: unit);
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
    }
  }

  Future<Unit?> createUnit({required CreateUnitRequest request}) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final createdUnit = await _createUnit(request);

      state = state.copyWith(
        isLoading: false,
        units: [createdUnit, ...state.units],
        selectedUnit: createdUnit,
      );

      return createdUnit;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
      return null;
    }
  }

  Future<Unit?> updateUnit({required Unit unit}) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final updatedUnit = await _updateUnit(unit);

      final updatedUnits = state.units.map((item) {
        if (item.id == updatedUnit.id) {
          return updatedUnit;
        }
        return item;
      }).toList();

      state = state.copyWith(
        isLoading: false,
        units: updatedUnits,
        selectedUnit: updatedUnit,
      );

      return updatedUnit;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
      return null;
    }
  }

  Future<bool> deleteUnit({required String unitId}) async {
    final normalizedUnitId = unitId.trim();
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _deleteUnit(normalizedUnitId);

      final remainingUnits = state.units
          .where((unit) => unit.id != normalizedUnitId)
          .toList();

      state = state.copyWith(
        isLoading: false,
        units: remainingUnits,
        clearSelectedUnit: state.selectedUnit?.id == normalizedUnitId,
      );

      return true;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
      return false;
    }
  }

  Future<bool> assignTenantUser({
    required String unitId,
    required String tenantUserId,
  }) async {
    final normalizedUnitId = unitId.trim();
    final normalizedTenantUserId = tenantUserId.trim();
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _assignTenantUser(
        unitId: normalizedUnitId,
        tenantUserId: normalizedTenantUserId,
      );

      // Update local state directly instead of doing an extra Firestore read.
      final now = DateTime.now();
      final updatedUnits = state.units.map((u) {
        if (u.id == normalizedUnitId) {
          return u.copyWith(
            tenantUserId: normalizedTenantUserId,
            status: UnitStatus.occupied,
            updatedAt: now,
          );
        }
        return u;
      }).toList();

      final current = state.selectedUnit;
      final updatedSelected =
          (current != null && current.id == normalizedUnitId)
          ? current.copyWith(
              tenantUserId: normalizedTenantUserId,
              status: UnitStatus.occupied,
              updatedAt: now,
            )
          : current;

      state = state.copyWith(
        isLoading: false,
        units: updatedUnits,
        selectedUnit: updatedSelected,
      );

      return true;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
      return false;
    }
  }

  Future<bool> removeTenantUser({required String unitId}) async {
    final normalizedUnitId = unitId.trim();
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _removeTenantUser(unitId: normalizedUnitId);

      // Update local state directly instead of doing an extra Firestore read.
      final now = DateTime.now();
      final updatedUnits = state.units.map((u) {
        if (u.id == normalizedUnitId) {
          return u.copyWith(
            tenantUserId: null,
            status: UnitStatus.available,
            updatedAt: now,
          );
        }
        return u;
      }).toList();

      final current = state.selectedUnit;
      final updatedSelected =
          (current != null && current.id == normalizedUnitId)
          ? current.copyWith(
              tenantUserId: null,
              status: UnitStatus.available,
              updatedAt: now,
            )
          : current;

      state = state.copyWith(
        isLoading: false,
        units: updatedUnits,
        selectedUnit: updatedSelected,
      );

      return true;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(error),
      );
      return false;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void clearSelectedUnit() {
    state = state.copyWith(clearSelectedUnit: true);
  }
}
