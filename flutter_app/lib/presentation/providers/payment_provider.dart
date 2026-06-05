import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/payment_repository.dart';
import '../../data/repositories/payment_repository_impl.dart';
import '../../data/datasources/remote/api_client.dart';
import 'auth_provider.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepositoryImpl(ref.watch(apiClientProvider));
});

class PaymentState {
  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? initiationData;

  PaymentState({
    this.isLoading = false,
    this.error,
    this.initiationData,
  });

  PaymentState copyWith({
    bool? isLoading,
    String? error,
    Map<String, dynamic>? initiationData,
  }) {
    return PaymentState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      initiationData: initiationData ?? this.initiationData,
    );
  }
}

class PaymentNotifier extends StateNotifier<PaymentState> {
  final PaymentRepository _repository;

  PaymentNotifier(this._repository) : super(PaymentState());

  Future<void> initiatePayment({
    required String bookingId,
    required double amount,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final data = await _repository.initiatePayment(
        bookingId: bookingId,
        amount: amount,
      );
      state = state.copyWith(isLoading: false, initiationData: data);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> cleanupPayment(String paymentId) async {
    try {
      await _repository.cleanupPayment(paymentId);
    } catch (e) {
      // Log error but don't disrupt UI
      print('Cleanup error: $e');
    }
  }

  Future<bool> confirmPayment(String paymentId) async {
    try {
      final success = await _repository.confirmPayment(paymentId);
      if (!success) {
         state = state.copyWith(error: "Payment confirmation failed on server side");
         return false;
      }
      return true;
    } catch (e) {
      // Log error but don't disrupt UI
      print('Manual confirmation error: $e');
      state = state.copyWith(error: "Manual confirmation error: $e");
      return false;
    }
  }
}

final paymentNotifierProvider =
    StateNotifierProvider<PaymentNotifier, PaymentState>((ref) {
  return PaymentNotifier(ref.watch(paymentRepositoryProvider));
});

// Provider for operator payments history
final operatorPaymentsProvider = FutureProvider<List<dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get('/payments/operator');
    if (response.data['success']) {
      final payments = response.data['data'] as List;
      // Convert Firebase Timestamp objects to DateTime for Flutter compatibility
      return payments.map((payment) {
        final convertedPayment = Map<String, dynamic>.from(payment);
        
        // Convert Timestamp fields to DateTime
        if (convertedPayment['createdAt'] != null) {
          if (convertedPayment['createdAt'] is Map && convertedPayment['createdAt']['_seconds'] != null) {
            convertedPayment['createdAt'] = DateTime.fromMillisecondsSinceEpoch(
              convertedPayment['createdAt']['_seconds'] * 1000
            );
          }
        }
        
        if (convertedPayment['updatedAt'] != null) {
          if (convertedPayment['updatedAt'] is Map && convertedPayment['updatedAt']['_seconds'] != null) {
            convertedPayment['updatedAt'] = DateTime.fromMillisecondsSinceEpoch(
              convertedPayment['updatedAt']['_seconds'] * 1000
            );
          }
        }
        
        if (convertedPayment['refundedAt'] != null) {
          if (convertedPayment['refundedAt'] is Map && convertedPayment['refundedAt']['_seconds'] != null) {
            convertedPayment['refundedAt'] = DateTime.fromMillisecondsSinceEpoch(
              convertedPayment['refundedAt']['_seconds'] * 1000
            );
          }
        }
        
        if (convertedPayment['travelDate'] != null) {
          if (convertedPayment['travelDate'] is Map && convertedPayment['travelDate']['_seconds'] != null) {
            convertedPayment['travelDate'] = DateTime.fromMillisecondsSinceEpoch(
              convertedPayment['travelDate']['_seconds'] * 1000
            );
          }
        }
        
        return convertedPayment;
      }).toList();
    }
    return [];
  } catch (e) {
    print('Failed to fetch operator payments: $e');
    // Return empty list instead of mock data on error
    return [];
  }
});

// Provider for operator payments history with filtering
final operatorPaymentsWithFilterProvider = FutureProvider.family<List<dynamic>, Map<String, dynamic>>((ref, filters) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final queryParams = <String, dynamic>{};
    
    if (filters['status'] != null && filters['status'] != 'all') {
      queryParams['status'] = filters['status'];
    }
    
    if (filters['limit'] != null) {
      queryParams['limit'] = filters['limit'];
    }
    
    if (filters['offset'] != null) {
      queryParams['offset'] = filters['offset'];
    }
    
    final response = await apiClient.get('/payments/operator', queryParameters: queryParams);
    if (response.data['success']) {
      return response.data['data'] as List;
    }
    return [];
  } catch (e) {
    print('Failed to fetch filtered operator payments: $e');
    return [];
  }
});

// Provider for payment refunds
final refundPaymentProvider = StateNotifierProvider<RefundPaymentNotifier, AsyncValue<bool?>>((ref) {
  return RefundPaymentNotifier(ref.watch(apiClientProvider));
});

class RefundPaymentNotifier extends StateNotifier<AsyncValue<bool?>> {
  final ApiClient _apiClient;

  RefundPaymentNotifier(this._apiClient) : super(const AsyncValue.data(null));

  Future<void> processRefund({
    required String paymentId,
    required double amount,
    required String reason,
  }) async {
    state = const AsyncValue.loading();
    
    try {
      // Use the actual refund API endpoint
      final response = await _apiClient.post('/payments/operator/refund', data: {
        'paymentId': paymentId,
        'amount': amount,
        'reason': reason,
      });
      
      if (response.data['success']) {
        state = const AsyncValue.data(true);
      } else {
        throw Exception(response.data['message'] ?? 'Failed to process refund');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  void resetState() {
    state = const AsyncValue.data(null);
  }
}
