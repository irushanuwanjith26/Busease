import 'package:intl/intl.dart';

class Formatters {
  // Format currency (LKR)
  static String formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      symbol: 'LKR ',
      decimalDigits: 2,
    );
    return formatter.format(amount);
  }
  
  // Format date
  static String formatDate(DateTime date) {
    return DateFormat('MMM dd, yyyy').format(date);
  }
  
  // Format time
  static String formatTime(DateTime time) {
    return DateFormat('hh:mm a').format(time);
  }
  
  // Format date and time
  static String formatDateTime(DateTime dateTime) {
    return DateFormat('MMM dd, yyyy hh:mm a').format(dateTime);
  }
  
  // Format duration
  static String formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else {
      return '${minutes}m';
    }
  }
  
  // Format phone number
  static String formatPhoneNumber(String phone) {
    // Remove all non-digits
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    
    // Format as +94 XX XXX XXXX
    if (digits.startsWith('94') && digits.length == 11) {
      return '+94 ${digits.substring(2, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
    } else if (digits.startsWith('0') && digits.length == 10) {
      return '0${digits.substring(1, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
    }
    
    return phone;
  }
  
  // Format seat numbers
  static String formatSeatNumbers(List<String> seats) {
    if (seats.isEmpty) return '';
    if (seats.length == 1) return seats[0];
    if (seats.length == 2) return '${seats[0]}, ${seats[1]}';
    return '${seats[0]}, ${seats[1]} +${seats.length - 2} more';
  }
  
  // Format distance
  static String formatDistance(double kilometers) {
    return '${kilometers.toStringAsFixed(1)} km';
  }
  
  // Format countdown timer
  static String formatCountdown(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}
