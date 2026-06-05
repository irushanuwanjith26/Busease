import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/api_constants.dart';

class ApiClient {
  late final Dio _dio;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _cachedToken;
  DateTime? _tokenExpiry;

  ApiClient() {
    String baseUrl =
        dotenv.get('API_BASE_URL', fallback: 'http://192.168.1.14:5000/api');

    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: ApiConstants.connectTimeout,
      receiveTimeout: ApiConstants.receiveTimeout,
      headers: {
        'Content-Type': 'application/json',
      },
    ));

    // Add interceptor for auth token and logging
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final user = _auth.currentUser;
        if (user != null) {
          // Only refresh token if needed (Firebase caches internally,
          // but we can add an extra layer to avoid the async await overhead
          // when many requests happen at once)
          if (_cachedToken == null ||
              _tokenExpiry == null ||
              DateTime.now().isAfter(_tokenExpiry!)) {
            _cachedToken = await user.getIdToken();
            _tokenExpiry = DateTime.now().add(const Duration(minutes: 45));
          }
          options.headers['Authorization'] = 'Bearer $_cachedToken';
        }
        return handler.next(options);
      },
      onError: (DioException e, handler) {
        // Clear token on 401 just in case
        if (e.response?.statusCode == 401) {
          _cachedToken = null;
          _tokenExpiry = null;
        }
        print('API Error: ${e.response?.statusCode} - ${e.message}');
        return handler.next(e);
      },
    ));
  }

  // GET request
  Future<Response> get(String path,
      {Map<String, dynamic>? queryParameters}) async {
    try {
      return await _dio.get(path, queryParameters: queryParameters);
    } catch (e) {
      rethrow;
    }
  }

  // POST request
  Future<Response> post(String path, {dynamic data}) async {
    try {
      return await _dio.post(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // PUT request
  Future<Response> put(String path, {dynamic data}) async {
    try {
      return await _dio.put(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // DELETE request
  Future<Response> delete(String path, {dynamic data}) async {
    try {
      return await _dio.delete(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // Send verification email via backend
  Future<Response> sendVerificationEmail({
    required String userId,
    required String email,
    required String name,
  }) async {
    try {
      return await post('/auth/send-verification-email', data: {
        'userId': userId,
        'email': email,
        'name': name,
      });
    } catch (e) {
      rethrow;
    }
  }

  // Verify email with OTP code via backend
  Future<Response> verifyOtp({
    required String email,
    required String otp,
  }) async {
    try {
      return await post('/auth/verify-otp', data: {
        'email': email,
        'otp': otp,
      });
    } catch (e) {
      rethrow;
    }
  }

  // Download file
  Future<Response> download(String path, String savePath) async {
    try {
      return await _dio.download(path, savePath);
    } catch (e) {
      rethrow;
    }
  }

  // Getter to access the underlying Dio instance
  Dio get dio => _dio;
}
