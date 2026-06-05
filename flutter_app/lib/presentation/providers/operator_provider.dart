import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/operator_models.dart';
import '../../data/models/bus_model.dart' as bus;
import '../../data/models/schedule_model.dart' as schedule;
import '../../data/models/booking_model.dart';
import '../providers/auth_provider.dart';

// Operator Analytics Provider
final operatorAnalyticsProvider = StateNotifierProvider<
    OperatorAnalyticsNotifier, AsyncValue<OperatorAnalytics>>((ref) {
  return OperatorAnalyticsNotifier(ref);
});

class OperatorAnalyticsNotifier
    extends StateNotifier<AsyncValue<OperatorAnalytics>> {
  final Ref ref;

  OperatorAnalyticsNotifier(this.ref) : super(const AsyncValue.loading());

  Future<void> loadAnalytics({String? startDate, String? endDate}) async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      Map<String, dynamic> params = {};
      if (startDate != null) params['startDate'] = startDate;
      if (endDate != null) params['endDate'] = endDate;

      final response =
          await apiClient.get('/operators/analytics', queryParameters: params);

      if (response.statusCode == 200 && response.data['success'] == true) {
        final analytics = OperatorAnalytics.fromJson(response.data['data']);
        state = AsyncValue.data(analytics);
      } else {
        throw Exception('Failed to load analytics');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }
}

// Operator Buses Provider
final operatorBusesProvider = StateNotifierProvider<OperatorBusesNotifier,
    AsyncValue<List<bus.BusModel>>>((ref) {
  return OperatorBusesNotifier(ref);
});

class OperatorBusesNotifier
    extends StateNotifier<AsyncValue<List<bus.BusModel>>> {
  final Ref ref;

  OperatorBusesNotifier(this.ref) : super(const AsyncValue.loading()) {
    loadBuses();
  }

  Future<void> loadBuses() async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final response = await apiClient.get('/operators/buses');

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> busesData = response.data['data'] as List<dynamic>;
        final buses =
            busesData.map((json) => bus.BusModel.fromJson(json)).toList();
        state = AsyncValue.data(buses);
      } else {
        throw Exception('Failed to load buses');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<bool> addBus(bus.BusModel busData) async {
    try {
      final apiClient = ref.read(apiClientProvider);

      final response =
          await apiClient.post('/operators/buses', data: busData.toJson());

      if (response.statusCode == 201 && response.data['success'] == true) {
        // Reload buses to get updated list
        await loadBuses();
        return true;
      }
      return false;
    } catch (e) {
      print('Error adding bus: $e');
      return false;
    }
  }
}

// Operator Schedules Provider
final operatorSchedulesProvider = StateNotifierProvider<
    OperatorSchedulesNotifier, AsyncValue<List<schedule.ScheduleModel>>>((ref) {
  return OperatorSchedulesNotifier(ref);
});

class OperatorSchedulesNotifier
    extends StateNotifier<AsyncValue<List<schedule.ScheduleModel>>> {
  final Ref ref;

  OperatorSchedulesNotifier(this.ref) : super(const AsyncValue.loading()) {
    loadSchedules();
  }

  Future<void> loadSchedules() async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final response = await apiClient.get('/operators/schedules');

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> schedulesData =
            response.data['data'] as List<dynamic>;
        final schedules = schedulesData
            .map((json) => schedule.ScheduleModel.fromJson(json))
            .toList();
        state = AsyncValue.data(schedules);
      } else {
        throw Exception('Failed to load schedules');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<bool> createSchedule(schedule.ScheduleModel scheduleData) async {
    try {
      final apiClient = ref.read(apiClientProvider);

      final response = await apiClient.post('/operators/schedules',
          data: scheduleData.toJson());

      if (response.statusCode == 201 && response.data['success'] == true) {
        await loadSchedules();
        return true;
      }
      return false;
    } catch (e) {
      print('Error creating schedule: $e');
      return false;
    }
  }

  Future<bool> updateSchedule(
      String scheduleId, Map<String, dynamic> updates) async {
    try {
      final apiClient = ref.read(apiClientProvider);

      final response = await apiClient.put('/operators/schedules/$scheduleId',
          data: updates);

      if (response.statusCode == 200 && response.data['success'] == true) {
        await loadSchedules();
        return true;
      }
      return false;
    } catch (e) {
      print('Error updating schedule: $e');
      return false;
    }
  }

  Future<bool> deleteSchedule(String scheduleId) async {
    try {
      final apiClient = ref.read(apiClientProvider);

      final response =
          await apiClient.delete('/operators/schedules/$scheduleId');

      if (response.statusCode == 200 && response.data['success'] == true) {
        await loadSchedules();
        return true;
      }
      return false;
    } catch (e) {
      print('Error deleting schedule: $e');
      return false;
    }
  }
}

// Operator Bookings Provider
final operatorBookingsProvider = StateNotifierProvider<OperatorBookingsNotifier,
    AsyncValue<List<BookingModel>>>((ref) {
  return OperatorBookingsNotifier(ref);
});

class OperatorBookingsNotifier
    extends StateNotifier<AsyncValue<List<BookingModel>>> {
  final Ref ref;

  OperatorBookingsNotifier(this.ref) : super(const AsyncValue.loading()) {
    loadBookings();
  }

  Future<void> loadBookings() async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final response = await apiClient.get('/operators/bookings');

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> bookingsData =
            response.data['data'] as List<dynamic>;
        final bookings =
            bookingsData.map((json) => BookingModel.fromJson(json)).toList();
        state = AsyncValue.data(bookings);
      } else {
        throw Exception('Failed to load bookings');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }
}

// Revenue Report Provider
final revenueReportProvider = StateNotifierProvider.family<
    RevenueReportNotifier,
    AsyncValue<RevenueReport>,
    RevenueReportParams>((ref, params) {
  return RevenueReportNotifier(ref, params);
});

class RevenueReportNotifier extends StateNotifier<AsyncValue<RevenueReport>> {
  final Ref ref;
  final RevenueReportParams params;

  RevenueReportNotifier(this.ref, this.params)
      : super(const AsyncValue.loading()) {
    loadReport();
  }

  Future<void> loadReport() async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final queryParams = {
        'groupBy': params.groupBy,
        if (params.startDate != null) 'startDate': params.startDate,
        if (params.endDate != null) 'endDate': params.endDate,
      };

      final response = await apiClient.get('/operators/revenue-report',
          queryParameters: queryParams);

      if (response.statusCode == 200 && response.data['success'] == true) {
        final report = RevenueReport.fromJson(response.data['data']);
        state = AsyncValue.data(report);
      } else {
        throw Exception('Failed to load revenue report');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }
}

// Notification Provider
final notificationProvider =
    StateNotifierProvider<NotificationNotifier, AsyncValue<void>>((ref) {
  return NotificationNotifier(ref);
});

class NotificationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref ref;

  NotificationNotifier(this.ref) : super(const AsyncValue.data(null));

  Future<bool> sendNotification({
    String? scheduleId,
    required String subject,
    required String message,
    List<String>? userIds,
    String notificationType = 'general',
  }) async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final data = {
        'subject': subject,
        'message': message,
        'notificationType': notificationType,
        if (scheduleId != null) 'scheduleId': scheduleId,
        if (userIds != null) 'userIds': userIds,
      };

      final response =
          await apiClient.post('/operators/notifications/send', data: data);

      if (response.statusCode == 200 && response.data['success'] == true) {
        state = const AsyncValue.data(null);
        return true;
      }

      state =
          AsyncValue.error('Failed to send notification', StackTrace.current);
      return false;
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
      return false;
    }
  }

  Future<List<NotificationTemplate>> getTemplates() async {
    try {
      final apiClient = ref.read(apiClientProvider);

      final response =
          await apiClient.get('/operators/notifications/templates');

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> templatesData =
            response.data['data'] as List<dynamic>;
        return templatesData
            .map((json) => NotificationTemplate.fromJson(json))
            .toList();
      } else {
        throw Exception('Failed to load templates');
      }
    } catch (e) {
      print('Error loading templates: $e');
      return [];
    }
  }
}

// Schedule Seats Provider
final scheduleSeatsProvider = StateNotifierProvider.family<
    ScheduleSeatsNotifier,
    AsyncValue<ScheduleSeatsData>,
    String>((ref, scheduleId) {
  return ScheduleSeatsNotifier(ref, scheduleId);
});

class ScheduleSeatsNotifier
    extends StateNotifier<AsyncValue<ScheduleSeatsData>> {
  final Ref ref;
  final String scheduleId;

  ScheduleSeatsNotifier(this.ref, this.scheduleId)
      : super(const AsyncValue.loading()) {
    loadSeats();
  }

  Future<void> loadSeats() async {
    try {
      state = const AsyncValue.loading();

      final apiClient = ref.read(apiClientProvider);

      final response =
          await apiClient.get('/operators/schedules/$scheduleId/seats');

      if (response.statusCode == 200 && response.data['success'] == true) {
        final seatsData = ScheduleSeatsData.fromJson(response.data['data']);
        state = AsyncValue.data(seatsData);
      } else {
        throw Exception('Failed to load seats');
      }
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }
}

// Helper classes for parameters
class RevenueReportParams {
  final String groupBy;
  final String? startDate;
  final String? endDate;

  RevenueReportParams({
    required this.groupBy,
    this.startDate,
    this.endDate,
  });
}
