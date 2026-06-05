class RouteConstants {
  // Auth routes
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String otpVerification = '/otp-verification';
  
  // Main routes
  static const String home = '/home';
  static const String searchResults = '/search-results';
  static const String seatSelection = '/seat-selection';
  static const String passengerDetails = '/passenger-details';
  static const String payment = '/payment';
  static const String bookingConfirmation = '/booking-confirmation';
  static const String bookingHistory = '/booking-history';
  static const String profile = '/profile';
  
  // Operator routes
  static const String operatorDashboard = '/operator/dashboard';
  static const String operatorBuses = '/operator/buses';
  static const String operatorSchedules = '/operator/schedules';
  static const String operatorReports = '/operator/reports';
  
  // Operator routes (operators are admins in this system)
  static const String operatorAnalytics = '/operator/analytics';
}
