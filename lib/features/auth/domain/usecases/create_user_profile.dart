// noinspection SpellCheckingInspection
// ignore_for_file: prefer_initializing_formals

import '../entities/app_user.dart';
import '../repositories/user_profile_repository.dart';

class CreateUserProfile {
  final UserProfileRepository _repository;

  const CreateUserProfile({required UserProfileRepository repository})
    : _repository = repository;

  Future<void> call(AppUser user) async {
    if (user.uid.trim().isEmpty) {
      throw ArgumentError('User UID cannot be empty.');
    }

    if (user.publicId.trim().isEmpty) {
      throw ArgumentError('User public ID cannot be empty.');
    }

    if (user.name.trim().isEmpty) {
      throw ArgumentError('User name cannot be empty.');
    }

    await _repository.createUser(user);
  }
}
