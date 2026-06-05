import 'package:firebase_auth/firebase_auth.dart';
import '../../data/models/user_model.dart';

abstract class AuthRepository {
  Stream<User?> get authStateChanges;
  User? get currentUser;

  Future<UserModel?> login({
    required String email,
    required String password,
  });

  Future<UserModel?> register({
    required String email,
    required String password,
    required String name,
    required String phone,
    String role,
  });

  Future<void> logout();

  Future<UserModel?> getUserData(String uid);

  Future<void> sendPasswordResetEmail(String email);

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(String, int?) onCodeSent,
    required Function(FirebaseAuthException) onVerificationFailed,
    required Function(String) onCodeAutoRetrievalTimeout,
    required Function(PhoneAuthCredential) onVerificationCompleted,
  });

  Future<UserModel?> signInWithCredential(AuthCredential credential);
  Future<void> verifyOtp({required String email, required String otp});
}
