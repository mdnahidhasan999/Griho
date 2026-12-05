// noinspection SpellCheckingInspection
import 'package:firebase_auth/firebase_auth.dart';

class CurrentUserService {
  final FirebaseAuth _firebaseAuth;

  CurrentUserService({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  User? get currentUser => _firebaseAuth.currentUser;

  String? get currentUid => currentUser?.uid;

  String? get currentEmail => currentUser?.email;

  bool get isAuthenticated => currentUser != null;

  bool get isEmailVerified => currentUser?.emailVerified ?? false;

  User get requiredUser {
    final user = currentUser;
    if (user == null) {
      throw StateError('A Firebase authenticated user is required.');
    }
    return user;
  }

  String get requiredUid => requiredUser.uid;
}
