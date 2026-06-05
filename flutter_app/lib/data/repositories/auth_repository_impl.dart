import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';
import '../datasources/remote/api_client.dart';

class AuthRepositoryImpl implements AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final ApiClient _apiClient;

  AuthRepositoryImpl(this._auth, this._firestore, this._apiClient);

  @override
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  @override
  User? get currentUser => _auth.currentUser;

  @override
  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        // Fetch user data from Firestore
        final userData = await getUserData(credential.user!.uid);

        // If user data doesn't exist in Firestore, create it
        if (userData == null) {
          final newUser = UserModel(
            uid: credential.user!.uid,
            email: credential.user!.email ?? email,
            name: credential.user!.displayName ?? 'User',
            phone: credential.user!.phoneNumber ?? '',
            role: 'passenger',
            createdAt: DateTime.now(),
            updatedAt: null,
          );

          await _firestore
              .collection('users')
              .doc(credential.user!.uid)
              .set(newUser.toJson()
                ..['createdAt'] = FieldValue.serverTimestamp()
                ..remove('updatedAt'));

          return newUser;
        }

        return userData;
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<UserModel?> register({
    required String email,
    required String password,
    required String name,
    required String phone,
    String role = 'passenger',
  }) async {
    UserCredential? credential;
    String? userId;

    try {
      print('🔵 Starting registration for: $email with role: $role');

      // 1. Create user with Firebase Auth
      try {
        credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        userId = credential.user?.uid;
        print('✅ Firebase Auth user created: $userId');
      } catch (authError) {
        print('❌ Firebase Auth error: $authError');
        // Check if it's the PigeonUserDetails error but user was actually created
        if (authError.toString().contains('PigeonUserDetails')) {
          print(
              '⚠️  PigeonUserDetails error detected, checking if user exists...');
          // Wait a moment for Firebase to sync
          await Future.delayed(const Duration(milliseconds: 500));

          // Try to sign in to verify user was created
          try {
            final signInCredential = await _auth.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
            userId = signInCredential.user?.uid;
            print('✅ User exists, retrieved UID: $userId');
          } catch (signInError) {
            print('❌ User does not exist: $signInError');
            rethrow;
          }
        } else {
          rethrow;
        }
      }

      if (userId != null) {
        // 2. Create user document in Firestore
        final userModel = UserModel(
          uid: userId,
          email: email,
          name: name,
          phone: phone,
          role: role,
          createdAt: DateTime.now(),
          updatedAt: null,
        );

        print('🔵 Preparing to write to Firestore...');
        print('User data: ${userModel.toJson()}');

        // 3. Write to Firestore
        try {
          await _firestore
              .collection('users')
              .doc(userId)
              .set(userModel.toJson()
                ..['createdAt'] = FieldValue.serverTimestamp()
                ..remove('updatedAt'));

          print('✅ Firestore write successful!');
        } catch (firestoreError) {
          print('❌ Firestore write failed: $firestoreError');
          print('Error type: ${firestoreError.runtimeType}');
          rethrow;
        }

        // 4. Send verification email
        try {
          await _apiClient.sendVerificationEmail(
            userId: userId,
            email: email,
            name: name,
          );
          print('✅ Verification email triggered successfully');
        } catch (emailError) {
          print(
              '⚠️ Warning: Verification email failed to trigger: $emailError');
          // We don't rethrow here because the account was successfully created
        }

        // Return the user model directly
        return userModel;
      }
      return null;
    } catch (e, stackTrace) {
      print('❌ Registration error: $e');
      print('Stack trace: $stackTrace');

      // Only rollback if we have a credential and the error is not PigeonUserDetails
      if (credential?.user != null &&
          !e.toString().contains('PigeonUserDetails')) {
        print('🔄 Rolling back Firebase Auth user...');
        try {
          await credential!.user!.delete();
          print('✅ Rollback successful');
        } catch (deleteError) {
          print('❌ Rollback failed: $deleteError');
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    await _auth.signOut();
  }

  @override
  Future<UserModel?> getUserData(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists) {
      return UserModel.fromFirestore(doc);
    }
    return null;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(String, int?) onCodeSent,
    required Function(FirebaseAuthException) onVerificationFailed,
    required Function(String) onCodeAutoRetrievalTimeout,
    required Function(PhoneAuthCredential) onVerificationCompleted,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: onCodeAutoRetrievalTimeout,
    );
  }

  @override
  Future<UserModel?> signInWithCredential(AuthCredential credential) async {
    try {
      final userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user != null) {
        // Fetch user data from Firestore
        final userData = await getUserData(userCredential.user!.uid);

        // If user data doesn't exist in Firestore, create it
        if (userData == null) {
          final newUser = UserModel(
            uid: userCredential.user!.uid,
            email: userCredential.user!.email ?? '',
            name: userCredential.user!.displayName ?? 'User',
            phone: userCredential.user!.phoneNumber ?? '',
            role: 'passenger',
            createdAt: DateTime.now(),
            updatedAt: null,
          );

          await _firestore
              .collection('users')
              .doc(userCredential.user!.uid)
              .set(newUser.toJson()
                ..['createdAt'] = FieldValue.serverTimestamp()
                ..remove('updatedAt'));

          return newUser;
        }

        return userData;
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> verifyOtp({required String email, required String otp}) async {
    try {
      final response = await _apiClient.verifyOtp(email: email, otp: otp);
      if (response.data['success'] != true) {
        throw Exception(
            response.data['error']?['message'] ?? 'Verification failed');
      }
    } catch (e) {
      rethrow;
    }
  }
}
