import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../data/models/booking_model.dart';
import 'auth_provider.dart';

// Provider for fetching a single booking by ID
final bookingDetailProvider =
    FutureProvider.family<BookingModel?, String>((ref, bookingId) async {
  try {
    final apiClient = ref.watch(apiClientProvider);

    final response = await apiClient.get('/bookings/$bookingId');
    final responseData = response.data;

    if (responseData['success'] == true) {
      final bookingData = responseData['data'];
      return BookingModel.fromJson(bookingData);
    } else {
      throw Exception(
          responseData['error']['message'] ?? 'Failed to fetch booking');
    }
  } catch (e) {
    rethrow;
  }
});

// Provider for fetching user's booking list
final userBookingsProvider = FutureProvider<List<BookingModel>>((ref) async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not authenticated');

    final apiClient = ref.watch(apiClientProvider);

    final response = await apiClient.get('/bookings/user/${user.uid}');
    final responseData = response.data;

    if (responseData['success'] == true) {
      final List bookingsData = responseData['data'];
      return bookingsData.map((json) => BookingModel.fromJson(json)).toList();
    } else {
      throw Exception(
          responseData['error']['message'] ?? 'Failed to fetch bookings');
    }
  } catch (e) {
    rethrow;
  }
});
