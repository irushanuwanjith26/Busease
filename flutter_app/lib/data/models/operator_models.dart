
// Operator Analytics Models
class OperatorAnalytics {
  final AnalyticsOverview overview;
  final Map<String, int> bookingsByStatus;
  final Map<String, double> revenueByDate;
  final List<TopRoute> topRoutes;
  final List<MonthlyStats> monthlyStats;

  OperatorAnalytics({
    required this.overview,
    required this.bookingsByStatus,
    required this.revenueByDate,
    required this.topRoutes,
    required this.monthlyStats,
  });

  factory OperatorAnalytics.fromJson(Map<String, dynamic> json) {
    return OperatorAnalytics(
      overview: AnalyticsOverview.fromJson(json['overview'] ?? {}),
      bookingsByStatus: Map<String, int>.from(json['bookingsByStatus'] ?? {}),
      revenueByDate: Map<String, double>.from(
        (json['revenueByDate'] ?? {}).map((key, value) => MapEntry(key, value.toDouble()))
      ),
      topRoutes: (json['topRoutes'] as List<dynamic>? ?? [])
          .map((route) => TopRoute.fromJson(route))
          .toList(),
      monthlyStats: (json['monthlyStats'] as List<dynamic>? ?? [])
          .map((stat) => MonthlyStats.fromJson(stat))
          .toList(),
    );
  }
}

class AnalyticsOverview {
  final int totalBuses;
  final int totalBookings;
  final double totalRevenue;
  final int totalSchedules;
  final int confirmedBookings;
  final int cancelledBookings;
  final int pendingBookings;
  final double refundedAmount;
  final double occupancyRate;

  AnalyticsOverview({
    required this.totalBuses,
    required this.totalBookings,
    required this.totalRevenue,
    required this.totalSchedules,
    required this.confirmedBookings,
    required this.cancelledBookings,
    required this.pendingBookings,
    required this.refundedAmount,
    required this.occupancyRate,
  });

  factory AnalyticsOverview.fromJson(Map<String, dynamic> json) {
    return AnalyticsOverview(
      totalBuses: json['totalBuses'] ?? 0,
      totalBookings: json['totalBookings'] ?? 0,
      totalRevenue: (json['totalRevenue'] ?? 0).toDouble(),
      totalSchedules: json['totalSchedules'] ?? 0,
      confirmedBookings: json['confirmedBookings'] ?? 0,
      cancelledBookings: json['cancelledBookings'] ?? 0,
      pendingBookings: json['pendingBookings'] ?? 0,
      refundedAmount: (json['refundedAmount'] ?? 0).toDouble(),
      occupancyRate: (json['occupancyRate'] ?? 0).toDouble(),
    );
  }
}

class TopRoute {
  final String routeId;
  final String routeName;
  final double revenue;
  final int bookings;

  TopRoute({
    required this.routeId,
    required this.routeName,
    required this.revenue,
    required this.bookings,
  });

  factory TopRoute.fromJson(Map<String, dynamic> json) {
    return TopRoute(
      routeId: json['routeId'] ?? '',
      routeName: json['routeName'] ?? 'Unknown Route',
      revenue: (json['revenue'] ?? 0).toDouble(),
      bookings: json['bookings'] ?? 0,
    );
  }
}

class MonthlyStats {
  final String month;
  final double revenue;
  final int bookings;
  final int totalBookings;

  MonthlyStats({
    required this.month,
    required this.revenue,
    required this.bookings,
    required this.totalBookings,
  });

  factory MonthlyStats.fromJson(Map<String, dynamic> json) {
    return MonthlyStats(
      month: json['month'] ?? '',
      revenue: (json['revenue'] ?? 0).toDouble(),
      bookings: json['bookings'] ?? 0,
      totalBookings: json['totalBookings'] ?? 0,
    );
  }
}

// Bus Models
class BusModel {
  final String? busId;
  final String? operatorId;
  final String busNumber;
  final String busType;
  final int totalSeats;
  final List<String> amenities;
  final SeatLayout seatLayout;
  final String status;
  final DateTime? createdAt;

  BusModel({
    this.busId,
    this.operatorId,
    required this.busNumber,
    required this.busType,
    required this.totalSeats,
    required this.amenities,
    required this.seatLayout,
    this.status = 'active',
    this.createdAt,
  });

  factory BusModel.fromJson(Map<String, dynamic> json) {
    return BusModel(
      busId: json['busId'],
      operatorId: json['operatorId'],
      busNumber: json['busNumber'] ?? '',
      busType: json['busType'] ?? 'Non-AC',
      totalSeats: json['totalSeats'] ?? 0,
      amenities: List<String>.from(json['amenities'] ?? []),
      seatLayout: SeatLayout.fromJson(json['seatLayout'] ?? {}),
      status: json['status'] ?? 'active',
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'busNumber': busNumber,
      'busType': busType,
      'totalSeats': totalSeats,
      'amenities': amenities,
      'seatLayout': seatLayout.toJson(),
    };
  }
}

class SeatLayout {
  final int rows;
  final int columns;
  final List<SeatPosition> seats;

  SeatLayout({
    required this.rows,
    required this.columns,
    required this.seats,
  });

  factory SeatLayout.fromJson(Map<String, dynamic> json) {
    return SeatLayout(
      rows: json['rows'] ?? 0,
      columns: json['columns'] ?? 4,
      seats: (json['seats'] as List<dynamic>? ?? [])
          .map((seat) => SeatPosition.fromJson(seat))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rows': rows,
      'columns': columns,
      'seats': seats.map((seat) => seat.toJson()).toList(),
    };
  }
}

class SeatPosition {
  final String seatNumber;
  final Position position;
  final bool isAvailable;

  SeatPosition({
    required this.seatNumber,
    required this.position,
    required this.isAvailable,
  });

  factory SeatPosition.fromJson(Map<String, dynamic> json) {
    return SeatPosition(
      seatNumber: json['seatNumber'] ?? '',
      position: Position.fromJson(json['position'] ?? {}),
      isAvailable: json['isAvailable'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'seatNumber': seatNumber,
      'position': position.toJson(),
      'isAvailable': isAvailable,
    };
  }
}

class Position {
  final int row;
  final int col;

  Position({
    required this.row,
    required this.col,
  });

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      row: json['row'] ?? 0,
      col: json['col'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'row': row,
      'col': col,
    };
  }
}

// Schedule Models
class ScheduleModel {
  final String? scheduleId;
  final String? operatorId;
  final String routeId;
  final String busId;
  final DateTime departureTime;
  final DateTime arrivalTime;
  final double pricePerSeat;
  final int availableSeats;
  final String status;
  final BusModel? bus;
  final RouteModel? route;
  final DateTime? createdAt;

  ScheduleModel({
    this.scheduleId,
    this.operatorId,
    required this.routeId,
    required this.busId,
    required this.departureTime,
    required this.arrivalTime,
    required this.pricePerSeat,
    required this.availableSeats,
    this.status = 'scheduled',
    this.bus,
    this.route,
    this.createdAt,
  });

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    return ScheduleModel(
      scheduleId: json['scheduleId'],
      operatorId: json['operatorId'],
      routeId: json['routeId'] ?? '',
      busId: json['busId'] ?? '',
      departureTime: DateTime.parse(json['departureTime']),
      arrivalTime: DateTime.parse(json['arrivalTime']),
      pricePerSeat: (json['pricePerSeat'] ?? 0).toDouble(),
      availableSeats: json['availableSeats'] ?? 0,
      status: json['status'] ?? 'scheduled',
      bus: json['bus'] != null ? BusModel.fromJson(json['bus']) : null,
      route: json['route'] != null ? RouteModel.fromJson(json['route']) : null,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'routeId': routeId,
      'busId': busId,
      'departureTime': departureTime.toIso8601String(),
      'arrivalTime': arrivalTime.toIso8601String(),
      'pricePerSeat': pricePerSeat,
    };
  }
}

class RouteModel {
  final String routeId;
  final String routeName;
  final String origin;
  final String destination;
  final double distance;
  final double baseFare;

  RouteModel({
    required this.routeId,
    required this.routeName,
    required this.origin,
    required this.destination,
    required this.distance,
    required this.baseFare,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    return RouteModel(
      routeId: json['routeId'] ?? '',
      routeName: json['routeName'] ?? '',
      origin: json['origin'] ?? '',
      destination: json['destination'] ?? '',
      distance: (json['distance'] ?? 0).toDouble(),
      baseFare: (json['baseFare'] ?? 0).toDouble(),
    );
  }
}

// Revenue Report Models
class RevenueReport {
  final List<RevenueReportItem> report;
  final RevenueReportSummary summary;

  RevenueReport({
    required this.report,
    required this.summary,
  });

  factory RevenueReport.fromJson(Map<String, dynamic> json) {
    return RevenueReport(
      report: (json['report'] as List<dynamic>? ?? [])
          .map((item) => RevenueReportItem.fromJson(item))
          .toList(),
      summary: RevenueReportSummary.fromJson(json['summary'] ?? {}),
    );
  }
}

class RevenueReportItem {
  final String period;
  final double revenue;
  final int bookings;
  final int tickets;

  RevenueReportItem({
    required this.period,
    required this.revenue,
    required this.bookings,
    required this.tickets,
  });

  factory RevenueReportItem.fromJson(Map<String, dynamic> json) {
    return RevenueReportItem(
      period: json['period'] ?? '',
      revenue: (json['revenue'] ?? 0).toDouble(),
      bookings: json['bookings'] ?? 0,
      tickets: json['tickets'] ?? 0,
    );
  }
}

class RevenueReportSummary {
  final double totalRevenue;
  final int totalBookings;
  final int totalTickets;
  final double averageBookingValue;

  RevenueReportSummary({
    required this.totalRevenue,
    required this.totalBookings,
    required this.totalTickets,
    required this.averageBookingValue,
  });

  factory RevenueReportSummary.fromJson(Map<String, dynamic> json) {
    return RevenueReportSummary(
      totalRevenue: (json['totalRevenue'] ?? 0).toDouble(),
      totalBookings: json['totalBookings'] ?? 0,
      totalTickets: json['totalTickets'] ?? 0,
      averageBookingValue: (json['averageBookingValue'] ?? 0).toDouble(),
    );
  }
}

// Notification Models
class NotificationTemplate {
  final String id;
  final String name;
  final String subject;
  final String message;

  NotificationTemplate({
    required this.id,
    required this.name,
    required this.subject,
    required this.message,
  });

  factory NotificationTemplate.fromJson(Map<String, dynamic> json) {
    return NotificationTemplate(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      subject: json['subject'] ?? '',
      message: json['message'] ?? '',
    );
  }
}

// Seat Management Models
class ScheduleSeatsData {
  final String scheduleId;
  final List<SeatData> seats;
  final SeatsSummary summary;

  ScheduleSeatsData({
    required this.scheduleId,
    required this.seats,
    required this.summary,
  });

  factory ScheduleSeatsData.fromJson(Map<String, dynamic> json) {
    return ScheduleSeatsData(
      scheduleId: json['scheduleId'] ?? '',
      seats: (json['seats'] as List<dynamic>? ?? [])
          .map((seat) => SeatData.fromJson(seat))
          .toList(),
      summary: SeatsSummary.fromJson(json['summary'] ?? {}),
    );
  }
}

class SeatData {
  final String seatNumber;
  final String status;
  final DateTime? lockExpiry;
  final SeatBookingData? booking;

  SeatData({
    required this.seatNumber,
    required this.status,
    this.lockExpiry,
    this.booking,
  });

  factory SeatData.fromJson(Map<String, dynamic> json) {
    return SeatData(
      seatNumber: json['seatNumber'] ?? '',
      status: json['status'] ?? 'available',
      lockExpiry: json['lockExpiry'] != null 
          ? DateTime.parse(json['lockExpiry']) 
          : null,
      booking: json['booking'] != null 
          ? SeatBookingData.fromJson(json['booking']) 
          : null,
    );
  }
}

class SeatBookingData {
  final String bookingId;
  final String? passengerName;
  final String? passengerPhone;
  final String status;

  SeatBookingData({
    required this.bookingId,
    this.passengerName,
    this.passengerPhone,
    required this.status,
  });

  factory SeatBookingData.fromJson(Map<String, dynamic> json) {
    return SeatBookingData(
      bookingId: json['bookingId'] ?? '',
      passengerName: json['passengerName'],
      passengerPhone: json['passengerPhone'],
      status: json['status'] ?? 'confirmed',
    );
  }
}

class SeatsSummary {
  final int totalSeats;
  final int availableSeats;
  final int bookedSeats;
  final int lockedSeats;

  SeatsSummary({
    required this.totalSeats,
    required this.availableSeats,
    required this.bookedSeats,
    required this.lockedSeats,
  });

  factory SeatsSummary.fromJson(Map<String, dynamic> json) {
    return SeatsSummary(
      totalSeats: json['totalSeats'] ?? 0,
      availableSeats: json['availableSeats'] ?? 0,
      bookedSeats: json['bookedSeats'] ?? 0,
      lockedSeats: json['lockedSeats'] ?? 0,
    );
  }
}