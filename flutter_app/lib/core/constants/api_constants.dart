import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConstants {
  // Base URL
  static String get baseUrl => dotenv.env['API_BASE_URL']!;

  // Auth endpoints
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String sendOtp = '/auth/send-otp';
  static const String verifyOtp = '/auth/verify-otp';

  // Schedule endpoints
  static const String searchSchedules = '/schedules/search';
  static String scheduleDetails(String id) => '/schedules/$id';

  // Booking endpoints
  static const String createPaymentIntent =
      '/payments/initiate'; // Updated from create-intent
  static const String processRefund = '/payments/refund';

  // Booking endpoints
  static const String lockSeats = '/bookings/lock-seats';
  static const String createBooking = '/bookings/create';
  static String userBookings(String userId) => '/bookings/user/$userId';
  static String bookingDetails(String id) => '/bookings/$id';
  static String scheduleBookings(String scheduleId) =>
      '/bookings/schedule/$scheduleId';
  static const String cancelBooking =
      '/bookings/cancel'; // Changed to POST constant

  // Operator endpoints (operators are admins in this system)
  static const String operatorAnalytics = '/operators/analytics';
  static const String operatorBookings = '/operators/bookings';
  static const String operatorBuses =
      '/operators/buses'; // Get operator's buses
  static String updateBus(String busId) =>
      '/operators/buses/$busId'; // Update bus
  static String deleteBus(String busId) =>
      '/operators/buses/$busId'; // Delete bus
  static const String createBus = '/operators/buses'; // Create new bus
  static const String operatorSchedules = '/operators/schedules';

  // Timeouts
  static const Duration connectTimeout = Duration(seconds: 60);
  static const Duration receiveTimeout = Duration(seconds: 60);
}
