// noinspection SpellCheckingInspection
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/usecases/update_property_status.dart';
import 'property_provider.dart';

final updatePropertyStatusProvider = Provider<UpdatePropertyStatus>((ref) {
  final repository = ref.watch(propertyRepositoryProvider);

  return UpdatePropertyStatus(repository);
});
