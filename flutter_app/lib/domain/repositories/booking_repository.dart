import '../../data/models/booking_model.dart';

abstract class BookingRepository {
  Future<Map<String, dynamic>> lockSeats({
    required String scheduleId,
    required List<String> seatNumbers,
  });

  Future<BookingModel> createBooking({
    required String scheduleId,
    required List<String> seatNumbers,
    required Map<String, dynamic> passengerDetails,
  });

  Future<List<BookingModel>> getUserBookings(String userId);
  
  Future<Map<String, dynamic>> cancelBooking(String bookingId, String reason);
}
