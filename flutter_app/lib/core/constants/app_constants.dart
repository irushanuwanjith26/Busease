class AppConstants {
  // App info
  static const String appName = 'BusEase';
  static const String appVersion = '1.0.0';
  
  // Seat lock duration
  static const int seatLockDurationSeconds = 300; // 5 minutes
  
  // Booking status
  static const String bookingStatusPending = 'pending';
  static const String bookingStatusConfirmed = 'confirmed';
  static const String bookingStatusCancelled = 'cancelled';
  static const String bookingStatusRefunded = 'refunded';
  
  // Seat status
  static const String seatStatusAvailable = 'available';
  static const String seatStatusLocked = 'locked';
  static const String seatStatusBooked = 'booked';
  
  // User roles
  static const String rolePassenger = 'passenger';
  static const String roleOperator = 'operator'; // Operators are admins in this system
  
  // Bus types
  static const List<String> busTypes = [
    'AC',
    'Non-AC',
    'Semi-Luxury',
    'Luxury',
  ];
  
  // Refund policy
  static const int fullRefundHours = 24;
  static const int partialRefundHours = 12;
  static const int partialRefundPercentage = 50;
  
  // Pagination
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;
  
  // Validation
  static const int minPasswordLength = 8;
  static const int maxNameLength = 100;
  
  // Date formats
  static const String dateFormat = 'yyyy-MM-dd';
  static const String timeFormat = 'HH:mm';
  static const String dateTimeFormat = 'yyyy-MM-dd HH:mm';
  static const String displayDateFormat = 'MMM dd, yyyy';
  static const String displayTimeFormat = 'hh:mm a';
}
