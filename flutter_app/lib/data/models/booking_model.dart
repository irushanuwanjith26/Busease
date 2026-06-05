class BookingModel {
  final String bookingId;
  final String ticketNumber;
  final String busNumber;
  final String scheduleId;
  final List<String> seatNumbers;
  final double totalAmount;
  final String status;
  final DateTime bookedAt;
  final DateTime travelDate;
  final String origin;
  final String destination;
  final Map<String, dynamic> passengerDetails;
  final double? refundAmount;

  BookingModel({
    required this.bookingId,
    required this.ticketNumber,
    required this.busNumber,
    required this.scheduleId,
    required this.seatNumbers,
    required this.totalAmount,
    required this.status,
    required this.bookedAt,
    required this.travelDate,
    required this.origin,
    required this.destination,
    required this.passengerDetails,
    this.refundAmount,
  });

  String? get passengerName => passengerDetails['name'];
  String? get passengerEmail => passengerDetails['email'];
  String? get passengerPhone => passengerDetails['phone'];

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic date) {
      if (date == null) return DateTime.now();
      if (date is String) return DateTime.parse(date);
      if (date is Map && date['_seconds'] != null) {
        return DateTime.fromMillisecondsSinceEpoch(date['_seconds'] * 1000);
      }
      return DateTime.now();
    }

    // Handle busNumber from various possible locations in JSON
    String parseBusNumber(Map<String, dynamic> json) {
      if (json.containsKey('busNumber') && json['busNumber'] != null) {
        return json['busNumber'].toString();
      }
      if (json.containsKey('bus') && json['bus'] != null) {
        final bus = json['bus'];
        if (bus is Map && bus.containsKey('busNumber')) {
          return bus['busNumber']?.toString() ?? 'Unknown';
        }
      }
      // Fallback if not found
      return 'Unknown';
    }

    return BookingModel(
      bookingId: json['bookingId'],
      ticketNumber: json['ticketNumber'] ?? '',
      busNumber: parseBusNumber(json),
      scheduleId: json['scheduleId'],
      seatNumbers: List<String>.from(json['seatNumbers'] ?? []),
      totalAmount: (json['totalAmount'] as num).toDouble(),
      status: json['status'],
      bookedAt: parseDate(json['bookedAt']),
      travelDate: parseDate(json['travelDate']),
      origin: json['route']?['origin'] ?? '',
      destination: json['route']?['destination'] ?? '',
      passengerDetails:
          Map<String, dynamic>.from(json['passengerDetails'] ?? {}),
      refundAmount: (json['refundAmount'] as num?)?.toDouble(),
    );
  }
}
