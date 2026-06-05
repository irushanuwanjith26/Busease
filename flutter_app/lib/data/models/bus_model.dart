class BusModel {
  final String busId;
  final String busNumber;
  final String busType;
  final int totalSeats;
  final List<String> amenities;
  final Map<String, dynamic> seatLayout; // Rows, columns, and list of seats
  final String status; // active, inactive, maintenance

  BusModel({
    required this.busId,
    required this.busNumber,
    required this.busType,
    required this.totalSeats,
    required this.amenities,
    required this.seatLayout,
    this.status = 'active',
  });

  factory BusModel.fromJson(Map<String, dynamic> json) {
    return BusModel(
      busId: json['busId']?.toString() ?? '',
      busNumber: json['busNumber']?.toString() ?? '',
      busType: json['busType']?.toString() ?? '',
      totalSeats: json['totalSeats']?.toInt() ?? 0,
      amenities: List<String>.from(json['amenities'] ?? []),
      seatLayout: Map<String, dynamic>.from(json['seatLayout'] ?? {}),
      status: json['status']?.toString() ?? 'active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'busId': busId,
      'busNumber': busNumber,
      'busType': busType,
      'totalSeats': totalSeats,
      'amenities': amenities,
      'seatLayout': seatLayout,
      'status': status,
    };
  }
}
