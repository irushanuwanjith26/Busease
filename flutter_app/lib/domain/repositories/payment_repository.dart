abstract class PaymentRepository {
  Future<Map<String, dynamic>> initiatePayment({
    required String bookingId,
    required double amount,
  });

  Future<bool> verifyPayment(String paymentId);

  Future<bool> confirmPayment(String paymentId);

  Future<bool> cleanupPayment(String paymentId);
}
