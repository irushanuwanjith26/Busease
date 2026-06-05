import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../../data/repositories/schedule_repository_impl.dart';
import '../../data/models/schedule_model.dart';
import 'auth_provider.dart';
import '../../core/constants/api_constants.dart';

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  return ScheduleRepositoryImpl(ref.watch(apiClientProvider));
});

final searchSchedulesProvider =
    FutureProvider.family<List<ScheduleModel>, SearchParams>(
        (ref, params) async {
  final apiClient = ref.watch(apiClientProvider);
  final queryParams = {
    'origin': params.origin,
    'destination': params.destination,
    'date': params.date.toIso8601String().split('T')[0],
  };

  if (params.busType != null) queryParams['busType'] = params.busType!;
  if (params.minPrice != null) {
    queryParams['minPrice'] = params.minPrice.toString();
  }
  if (params.maxPrice != null) {
    queryParams['maxPrice'] = params.maxPrice.toString();
  }

  try {
    final response =
        await apiClient.get('/schedules/search', queryParameters: queryParams);
    if (response.data['success']) {
      final List data = response.data['data'];
      return data
          .map(
              (json) => ScheduleModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();
    }
    return [];
  } catch (e) {
    rethrow;
  }
});

final scheduleDetailsProvider =
    FutureProvider.family<ScheduleModel, String>((ref, scheduleId) {
  return ref.watch(scheduleRepositoryProvider).getScheduleDetails(scheduleId);
});

// Operator specific providers (operators are admins in this system)
final allOperatorsProvider = FutureProvider((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.get('/operators'); // Changed from /admin/operators
  if (response.data['success']) {
    return response.data['data'] as List;
  }
  return [];
});

final systemAnalyticsProvider = FutureProvider((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.get('/operators/analytics'); // Changed from /admin/analytics
  if (response.data['success']) {
    return response.data['data'] as Map<String, dynamic>;
  }
  return {};
});

final operatorAnalyticsProvider = FutureProvider((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    print('[ANALYTICS DEBUG] Fetching operator analytics...');
    final response = await apiClient.get(ApiConstants.operatorAnalytics);
    print('[ANALYTICS DEBUG] Response received: ${response.data}');
    
    if (response.data['success']) {
      final analyticsData = response.data['data'] as Map<String, dynamic>;
      print('[ANALYTICS DEBUG] Analytics data: $analyticsData');
      return analyticsData;
    }
    print('[ANALYTICS DEBUG] API call unsuccessful: ${response.data}');
    return {};
  } catch (e) {
    print('[ANALYTICS DEBUG] Error fetching analytics: $e');
    rethrow; // Re-throw to show error in UI
  }
});

final operatorSchedulesProvider =
    FutureProvider<List<ScheduleModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get(ApiConstants.operatorSchedules);
    if (response.data['success']) {
      final List data = response.data['data'];
      return data
          .map(
              (json) => ScheduleModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();
    }
    return [];
  } catch (e) {
    return [];
  }
});

final allRoutesProvider = FutureProvider((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final response = await apiClient.get('/routes');
  if (response.data['success']) {
    return response.data['data'] as List;
  }
  return [];
});

// Removed operatorBusesProvider and createBusProvider - now in bus_provider.dart

final createScheduleProvider =
    FutureProvider.family<bool, Map<String, dynamic>>((ref, data) async {
  final apiClient = ref.read(apiClientProvider);
  try {
    final response =
        await apiClient.post(ApiConstants.operatorSchedules, data: {
      ...data,
      'departureTime':
          DateTime.parse(data['departureTime']).toUtc().toIso8601String(),
      'arrivalTime':
          DateTime.parse(data['arrivalTime']).toUtc().toIso8601String(),
    });
    return response.data['success'];
  } catch (e) {
    rethrow;
  }
});

class SearchParams {
  final String origin;
  final String destination;
  final DateTime date;
  final String? busType;
  final double? minPrice;
  final double? maxPrice;

  SearchParams({
    required this.origin,
    required this.destination,
    required this.date,
    this.busType,
    this.minPrice,
    this.maxPrice,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchParams &&
          other.origin == origin &&
          other.destination == destination &&
          other.date == date &&
          other.busType == busType &&
          other.minPrice == minPrice &&
          other.maxPrice == maxPrice;

  @override
  int get hashCode =>
      Object.hash(origin, destination, date, busType, minPrice, maxPrice);
}
