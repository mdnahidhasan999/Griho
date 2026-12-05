// noinspection SpellCheckingInspection
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/datasources/firebase_auth_datasource.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  static final DateTime _fallbackTimestamp =
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  final FirebaseAuthDataSource _dataSource;

  FirebaseAuthRepository({FirebaseAuthDataSource? dataSource})
    : _dataSource = dataSource ?? FirebaseAuthDataSource();

  @override
  Stream<AppUser?> get authStateChanges {
    return _dataSource.authStateChanges
        .map((user) => user == null ? null : _mapFirebaseUser(user))
        .distinct();
  }

  @override
  AppUser? get currentUser {
    final user = _dataSource.currentUser;
    if (user == null) {
      return null;
    }
    return _mapFirebaseUser(user);
  }

  @override
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(String message) onVerificationFailed,
    required void Function() onAutoVerified,
  }) {
    return _dataSource.sendOtp(
      phoneNumber: phoneNumber.trim(),
      onCodeSent: onCodeSent,
      onVerificationFailed: onVerificationFailed,
      onAutoVerified: onAutoVerified,
    );
  }

  @override
  Future<AppUser> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = await _dataSource.verifyOtp(
      verificationId: verificationId.trim(),
      smsCode: smsCode.trim(),
    );

    final user = credential.user;
    if (user == null) {
      throw StateError(
        'OTP verification succeeded, but no authenticated user was returned.',
      );
    }

    return _mapFirebaseUser(user);
  }

  @override
  Future<void> signOut() {
    return _dataSource.signOut();
  }

  String? _optionalString(String? value, {bool lowercase = false}) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return lowercase ? trimmed.toLowerCase() : trimmed;
  }

  AppUser _mapFirebaseUser(User user) {
    final createdAt = user.metadata.creationTime ?? _fallbackTimestamp;
    final updatedAt = user.metadata.lastSignInTime ?? createdAt;

    return AppUser(
      uid: user.uid,
      publicId: '',
      name: user.displayName?.trim() ?? '',
      phoneNumber: _optionalString(user.phoneNumber),
      email: _optionalString(user.email, lowercase: true),
      photoUrl: _optionalString(user.photoURL),
      isActive: true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
