import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/repositories/booking_repository.dart';
import '../models/booking_model.dart';
import '../datasources/remote/api_client.dart';
import '../../core/constants/api_constants.dart';

class BookingRepositoryImpl implements BookingRepository {
  final ApiClient _apiClient;

  BookingRepositoryImpl(this._apiClient);

  @override
  Future<Map<String, dynamic>> lockSeats({
    required String scheduleId,
    required List<String> seatNumbers,
  }) async {
    try {
      final response = await _apiClient.post(ApiConstants.lockSeats, data: {
        'scheduleId': scheduleId,
        'seatNumbers': seatNumbers,
      });

      if (response.data['success']) {
        return response.data['data'];
      }
      throw Exception(response.data['error']?['message'] ?? 'Failed to lock seats');
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<BookingModel> createBooking({
    required String scheduleId,
    required List<String> seatNumbers,
    required Map<String, dynamic> passengerDetails,
  }) async {
    try {
      final response = await _apiClient.post(ApiConstants.createBooking, data: {
        'scheduleId': scheduleId,
        'seatNumbers': seatNumbers,
        'passengerDetails': passengerDetails,
      });

      if (response.data['success']) {
        return BookingModel.fromJson(response.data['data']);
      }
      throw Exception(response.data['error']?['message'] ?? 'Failed to create booking');
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<List<BookingModel>> getUserBookings(String userId) async {
    try {
      // Direct Firestore Implementation
      final db = FirebaseFirestore.instance;
      
      final bookingsSnapshot = await db
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .orderBy('bookedAt', descending: true)
          .get();

      return bookingsSnapshot.docs.map((doc) {
        final data = doc.data();
        // Convert Timestamps to ISO strings for existing fromJson or use explicit mapping
        // Assuming BookingModel.fromJson expects similar structure to API response
        return BookingModel.fromJson({
          ...data,
          'bookedAt': (data['bookedAt'] as Timestamp).toDate().toIso8601String(),
          'travelDate': (data['travelDate'] as Timestamp).toDate().toIso8601String(),
          'updatedAt': (data['updatedAt'] as Timestamp).toDate().toIso8601String(),
        });
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> cancelBooking(String bookingId, String reason) async {
    try {
      final response = await _apiClient.post(ApiConstants.cancelBooking, data: {
        'bookingId': bookingId,
        'reason': reason,
      });

      if (response.data['success']) {
        return response.data['data'];
      }
      throw Exception(response.data['error']?['message'] ?? 'Failed to cancel booking');
    } catch (e) {
      rethrow;
    }
  }
}
