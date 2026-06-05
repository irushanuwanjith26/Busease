import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';

class ErrorHandler {
  static String getMessage(dynamic error) {
    if (error is DioException) {
      if (error.response?.data != null && error.response?.data is Map) {
        final data = error.response?.data as Map;
        if (data['error'] != null && data['error']['message'] != null) {
          return data['error']['message'];
        }
        if (data['message'] != null) {
          return data['message'];
        }
      }
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'Connection timed out. Please try again.';
        case DioExceptionType.badResponse:
          return 'Server error. Please try again later.';
        case DioExceptionType.connectionError:
          return 'Network error. Please check your internet connection.';
        default:
          return 'An unexpected error occurred. Please try again.';
      }
    }
    
    if (error is Exception) {
      return error.toString().replaceAll('Exception: ', '');
    }

    return error.toString();
  }

  static String getFirebaseAuthErrorMessage(dynamic error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'The email address is not valid.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'user-not-found':
          return 'No account found with this email address.';
        case 'wrong-password':
          return 'Incorrect password. Please try again.';
        case 'email-already-in-use':
          return 'An account already exists with this email address.';
        case 'weak-password':
          return 'The password is too weak. Please use a stronger password.';
        case 'operation-not-allowed':
          return 'This operation is not allowed. Please contact support.';
        case 'invalid-credential':
          return 'Invalid credentials. Please check your email and password.';
        case 'account-exists-with-different-credential':
          return 'An account already exists with the same email but different sign-in method.';
        case 'invalid-verification-code':
          return 'The verification code is invalid. Please try again.';
        case 'invalid-verification-id':
          return 'The verification ID is invalid. Please request a new code.';
        case 'credential-already-in-use':
          return 'This credential is already associated with another account.';
        case 'requires-recent-login':
          return 'Please sign in again to complete this action.';
        case 'provider-already-linked':
          return 'This account is already linked to another provider.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'Network error. Please check your internet connection.';
        case 'timeout':
          return 'Request timeout. Please try again.';
        default:
          return error.message ??
              'An unexpected error occurred. Please try again.';
      }
    }

    // Handle generic errors
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('network')) {
      return 'Network error. Please check your internet connection.';
    }

    if (errorString.contains('timeout')) {
      return 'Request timeout. Please try again.';
    }

    if (errorString.contains('permission')) {
      return 'You do not have permission to perform this action.';
    }

    return 'An unexpected error occurred. Please try again.';
  }

  static String getFirestoreErrorMessage(dynamic error) {
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('permission')) {
      return 'You do not have permission to access this data.';
    }

    if (errorString.contains('not found')) {
      return 'The requested data was not found.';
    }

    if (errorString.contains('network')) {
      return 'Network error. Please check your internet connection.';
    }

    if (errorString.contains('unavailable')) {
      return 'Service temporarily unavailable. Please try again later.';
    }

    return 'An error occurred while accessing data. Please try again.';
  }
}
