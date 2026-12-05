// noinspection SpellCheckingInspection
import 'app_user.dart';

class AuthResult {
  final bool isNewUser;
  final AppUser? user;

  const AuthResult({required this.isNewUser, this.user});

  const AuthResult.newUser() : isNewUser = true, user = null;

  const AuthResult.existingUser(this.user) : isNewUser = false;

  bool get hasUser => user != null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthResult &&
        other.isNewUser == isNewUser &&
        other.user == user;
  }

  @override
  int get hashCode => Object.hash(isNewUser, user);

  @override
  String toString() => 'AuthResult(isNewUser: $isNewUser, user: $user)';
}
