import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/bus_model.dart';
import '../../core/constants/api_constants.dart';
import 'auth_provider.dart';

// Provider for fetching operator's buses (operators are admins, with refresh capability)
final operatorBusesProvider = FutureProvider<List<BusModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get(ApiConstants.operatorBuses);
    if (response.data['success']) {
      final List data = response.data['data'];
      return data
          .map((json) => BusModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();
    }
    return [];
  } catch (e) {
    throw Exception('Failed to fetch buses: $e');
  }
});

// Provider for creating a new bus
class CreateBusNotifier extends StateNotifier<AsyncValue<bool>> {
  CreateBusNotifier(this.ref) : super(const AsyncValue.data(false));

  final Ref ref;

  Future<bool> createBus(Map<String, dynamic> busData) async {
    state = const AsyncValue.loading();
    
    try {
      final apiClient = ref.read(apiClientProvider);
      
      // Generate a basic 2x20 seat layout if not provided
      if (!busData.containsKey('seatLayout')) {
        busData['seatLayout'] = _generateDefaultSeatLayout(busData['totalSeats']);
      }
      
      final response = await apiClient.post(ApiConstants.createBus, data: busData);
      
      if (response.data['success']) {
        state = const AsyncValue.data(true);
        // Refresh the buses list after successful creation
        ref.invalidate(operatorBusesProvider);
        return true;
      } else {
        final errorMessage = response.data['message'] ?? 'Failed to create bus';
        state = AsyncValue.error(errorMessage, StackTrace.current);
        return false;
      }
    } catch (e) {
      final errorMessage = e.toString().replaceAll('Exception: ', '');
      state = AsyncValue.error(errorMessage, StackTrace.current);
      return false;
    }
  }

  Map<String, dynamic> _generateDefaultSeatLayout(int totalSeats) {
    // Generate a simple 2x20 layout for buses
    final List<Map<String, dynamic>> seats = [];
    int seatNumber = 1;
    
    for (int row = 1; row <= (totalSeats / 4).ceil(); row++) {
      // Left side seats (A, B)
      for (String position in ['A', 'B']) {
        if (seatNumber <= totalSeats) {
          seats.add({
            'seatNumber': '${seatNumber}$position',
            'row': row,
            'column': position == 'A' ? 1 : 2,
            'position': position,
            'isAvailable': true,
            'type': 'regular'
          });
        }
      }
      
      // Right side seats (C, D)
      for (String position in ['C', 'D']) {
        if (seatNumber <= totalSeats) {
          seats.add({
            'seatNumber': '${seatNumber}$position',
            'row': row,
            'column': position == 'C' ? 3 : 4,
            'position': position,
            'isAvailable': true,
            'type': 'regular'
          });
        }
      }
      seatNumber++;
    }

    return {
      'totalRows': (totalSeats / 4).ceil(),
      'totalColumns': 4,
      'seats': seats,
      'aisles': [{'afterColumn': 2}] // Aisle between B and C
    };
  }
}

final createBusProvider = StateNotifierProvider<CreateBusNotifier, AsyncValue<bool>>((ref) {
  return CreateBusNotifier(ref);
});

// Provider for updating a bus
class UpdateBusNotifier extends StateNotifier<AsyncValue<bool>> {
  UpdateBusNotifier(this.ref) : super(const AsyncValue.data(false));

  final Ref ref;

  Future<bool> updateBus(String busId, Map<String, dynamic> busData) async {
    state = const AsyncValue.loading();
    
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.put(ApiConstants.updateBus(busId), data: busData);
      
      if (response.data['success']) {
        state = const AsyncValue.data(true);
        // Refresh the buses list after successful update
        ref.invalidate(operatorBusesProvider);
        return true;
      } else {
        final errorMessage = response.data['message'] ?? 'Failed to update bus';
        state = AsyncValue.error(errorMessage, StackTrace.current);
        return false;
      }
    } catch (e) {
      final errorMessage = e.toString().replaceAll('Exception: ', '');
      state = AsyncValue.error(errorMessage, StackTrace.current);
      return false;
    }
  }
}

final updateBusProvider = StateNotifierProvider<UpdateBusNotifier, AsyncValue<bool>>((ref) {
  return UpdateBusNotifier(ref);
});

// Provider for deleting a bus
class DeleteBusNotifier extends StateNotifier<AsyncValue<bool>> {
  DeleteBusNotifier(this.ref) : super(const AsyncValue.data(false));

  final Ref ref;

  Future<bool> deleteBus(String busId) async {
    state = const AsyncValue.loading();
    
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.delete(ApiConstants.deleteBus(busId));
      
      if (response.data['success']) {
        state = const AsyncValue.data(true);
        // Refresh the buses list after successful deletion
        ref.invalidate(operatorBusesProvider);
        return true;
      } else {
        final errorMessage = response.data['message'] ?? 'Failed to delete bus';
        state = AsyncValue.error(errorMessage, StackTrace.current);
        return false;
      }
    } catch (e) {
      final errorMessage = e.toString().replaceAll('Exception: ', '');
      state = AsyncValue.error(errorMessage, StackTrace.current);
      return false;
    }
  }
}

final deleteBusProvider = StateNotifierProvider<DeleteBusNotifier, AsyncValue<bool>>((ref) {
  return DeleteBusNotifier(ref);
});

// Convenience provider for refresh functionality
final refreshBusesProvider = Provider((ref) {
  return () => ref.invalidate(operatorBusesProvider);
});