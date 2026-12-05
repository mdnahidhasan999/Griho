// noinspection SpellCheckingInspection
import 'package:firebase_auth/firebase_auth.dart';

class FirebaseAuthDataSource {
  final FirebaseAuth _firebaseAuth;

  int? _lastResendToken;
  String? _lastPhoneNumber;

  FirebaseAuthDataSource({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(String message) onVerificationFailed,
    required void Function() onAutoVerified,
    bool forceResend = false,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final normalizedPhone = phoneNumber.trim();
    if (normalizedPhone.isEmpty) {
      onVerificationFailed('Please enter a valid phone number.');
      return;
    }

    final resendToken = (forceResend && _lastPhoneNumber == normalizedPhone)
        ? _lastResendToken
        : null;

    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: normalizedPhone,
      timeout: timeout,
      forceResendingToken: resendToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await _firebaseAuth.signInWithCredential(credential);
          onAutoVerified();
        } on FirebaseAuthException catch (e) {
          onVerificationFailed(_mapPhoneAuthError(e));
        } catch (_) {
          onVerificationFailed('Automatic phone verification failed.');
        }
      },
      verificationFailed: (FirebaseAuthException error) {
        onVerificationFailed(_mapPhoneAuthError(error));
      },
      codeSent: (String verificationId, int? token) {
        _lastPhoneNumber = normalizedPhone;
        _lastResendToken = token;
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    final cleanVerificationId = verificationId.trim();
    final cleanSmsCode = smsCode.trim();

    if (cleanVerificationId.isEmpty || cleanSmsCode.isEmpty) {
      throw ArgumentError('Verification ID and SMS code are required.');
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: cleanVerificationId,
      smsCode: cleanSmsCode,
    );

    return _firebaseAuth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    _lastResendToken = null;
    _lastPhoneNumber = null;
    await _firebaseAuth.signOut();
  }

  String _mapPhoneAuthError(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-phone-number' =>
        'The phone number format is invalid. Please include the country code.',
      'too-many-requests' =>
        'Too many verification attempts. Please wait a while and try again.',
      'quota-exceeded' =>
        'SMS verification quota reached. Please try again later.',
      'network-request-failed' =>
        'No internet connection. Please check your network and try again.',
      'session-expired' =>
        'The verification code has expired. Please request a new OTP.',
      'invalid-verification-code' => 'The OTP code you entered is incorrect.',
      'user-disabled' => 'This account has been disabled.',
      _ => error.message ?? 'Phone verification failed.',
    };
  }
}
