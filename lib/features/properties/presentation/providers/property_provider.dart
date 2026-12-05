// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/current_user_service.dart';
import '../../data/datasources/property_datasource.dart';
import '../../data/repositories/property_repository_impl.dart';
import '../../domain/entities/property.dart';
import '../../domain/repositories/property_repository.dart';
import 'current_owner_properties_provider.dart';

final currentUserServiceProvider = Provider<CurrentUserService>((ref) {
  return CurrentUserService();
});

final propertyDataSourceProvider = Provider<PropertyDataSource>((ref) {
  return PropertyDataSource();
});

final propertyRepositoryProvider = Provider<PropertyRepository>((ref) {
  return PropertyRepositoryImpl(
    dataSource: ref.watch(propertyDataSourceProvider),
    currentUserService: ref.watch(currentUserServiceProvider),
  );
});

/// Cache-first lookup: reactively reuses the matching item from
/// `currentOwnerPropertiesProvider` when already loaded.
final propertyByIdProvider = FutureProvider.family<Property?, String>((
  ref,
  propertyId,
) async {
  final normalizedId = propertyId.trim();
  if (normalizedId.isEmpty) {
    return null;
  }

  final cachedProperty = ref.watch(
    currentOwnerPropertiesProvider.select((asyncProperties) {
      final list = asyncProperties.value;
      if (list == null) {
        return null;
      }
      for (final property in list) {
        if (property.id.trim() == normalizedId) {
          return property;
        }
      }
      return null;
    }),
  );

  if (cachedProperty != null) {
    return cachedProperty;
  }

  final repository = ref.watch(propertyRepositoryProvider);
  return repository.getPropertyById(normalizedId);
});
