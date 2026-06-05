import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/repositories/payment_repository.dart';
import '../datasources/remote/api_client.dart';
import '../../core/constants/api_constants.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  final ApiClient _apiClient;

  PaymentRepositoryImpl(this._apiClient);

  @override
  Future<Map<String, dynamic>> initiatePayment({
    required String bookingId,
    required double amount,
  }) async {
    try {
      final response =
          await _apiClient.post(ApiConstants.createPaymentIntent, data: {
        'bookingId': bookingId,
        'amount': amount,
      });

      if (response.data['success']) {
        return response.data['data'];
      }
      throw Exception(
          response.data['error']?['message'] ?? 'Failed to initiate payment');
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<bool> verifyPayment(String paymentId) async {
    try {
      // Direct Firestore Verification (Read-only check)
      final db = FirebaseFirestore.instance;
      final doc = await db.collection('payments').doc(paymentId).get();

      if (doc.exists && doc.data()?['status'] == 'succeeded') {
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<bool> confirmPayment(String paymentId) async {
    try {
      final response = await _apiClient.post('/payments/confirm', data: {
        'paymentId': paymentId,
      });
      return response.data['success'] == true;
    } catch (e) {
      print('Confirmation error: $e');
      return false;
    }
  }

  @override
  Future<bool> cleanupPayment(String paymentId) async {
    try {
      final response = await _apiClient.delete('/payments/$paymentId/cleanup');
      return response.data['success'] == true;
    } catch (e) {
      return false;
    }
  }
}
