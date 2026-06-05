import 'bus_model.dart';
import 'route_model.dart';

class ScheduleModel {
  final String scheduleId;
  final RouteModel route;
  final BusModel bus;
  final String operatorId;
  final String companyName;
  final DateTime departureTime;
  final DateTime arrivalTime;
  final double pricePerSeat;
  final int availableSeats;
  final String status;

  ScheduleModel({
    required this.scheduleId,
    required this.route,
    required this.bus,
    required this.operatorId,
    required this.companyName,
    required this.departureTime,
    required this.arrivalTime,
    required this.pricePerSeat,
    required this.availableSeats,
    required this.status,
  });

  /// Handles both ISO-8601 strings and Firestore Timestamp maps
  /// e.g. {"_seconds": 1772388000, "_nanoseconds": 962000000}
  static DateTime _parseDateTime(dynamic value) {
    if (value is String) {
      return DateTime.parse(value);
    }
    if (value is Map) {
      final seconds = (value['_seconds'] as num).toInt();
      final nanoseconds = (value['_nanoseconds'] as num? ?? 0).toInt();
      return DateTime.fromMillisecondsSinceEpoch(
        seconds * 1000 + nanoseconds ~/ 1000000,
        isUtc: true,
      ).toLocal();
    }
    throw FormatException('Cannot parse DateTime from: $value');
  }

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    final operatorData = Map<String, dynamic>.from(json['operator'] ?? {});
    return ScheduleModel(
      scheduleId: json['scheduleId'] as String,
      route:
          RouteModel.fromJson(Map<String, dynamic>.from(json['route'] ?? {})),
      bus: BusModel.fromJson(Map<String, dynamic>.from(json['bus'] ?? {})),
      operatorId: operatorData['operatorId'] as String? ?? '',
      companyName: operatorData['companyName'] as String? ?? 'Unknown Operator',
      departureTime: _parseDateTime(json['departureTime']),
      arrivalTime: _parseDateTime(json['arrivalTime']),
      pricePerSeat: (json['pricePerSeat'] as num?)?.toDouble() ?? 0.0,
      availableSeats: (json['availableSeats'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'scheduleId': scheduleId,
      'routeId': route.routeId,
      'busId': bus.busId,
      'operatorId': operatorId,
      'companyName': companyName,
      'departureTime': departureTime.toIso8601String(),
      'arrivalTime': arrivalTime.toIso8601String(),
      'pricePerSeat': pricePerSeat,
      'availableSeats': availableSeats,
      'status': status,
    };
  }
}
