import 'package:busease/data/datasources/remote/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/route_model.dart';
import 'auth_provider.dart';

final routeRepositoryProvider = Provider((ref) {
  return RouteRepository(ref.watch(apiClientProvider));
});

class RouteRepository {
  final ApiClient _apiClient;

  RouteRepository(this._apiClient);

  Future<List<RouteModel>> getAllRoutes() async {
    final response = await _apiClient.get('/routes');
    if (response.data['success']) {
      final routesData = response.data['data'] as List;
      return routesData.map((json) => RouteModel.fromJson(json)).toList();
    }
    throw Exception('Failed to fetch routes');
  }

  Future<List<RouteModel>> getOperatorRoutes(String operatorId) async {
    final response = await _apiClient.get('/routes/operator/$operatorId');
    if (response.data['success']) {
      final routesData = response.data['data'] as List;
      return routesData.map((json) => RouteModel.fromJson(json)).toList();
    }
    throw Exception('Failed to fetch operator routes');
  }

  Future<RouteModel> createRoute({
    required String routeName,
    required String origin,
    required String destination,
    required double distance,
  }) async {
    final response = await _apiClient.post('/routes', data: {
      'routeName': routeName,
      'origin': origin,
      'destination': destination,
      'distance': distance,
    });

    if (response.data['success']) {
      return RouteModel.fromJson(response.data['data']);
    }
    throw Exception(response.data['message'] ?? 'Failed to create route');
  }

  Future<RouteModel> updateRoute({
    required String routeId,
    required String routeName,
    required String origin,
    required String destination,
    required double distance,
  }) async {
    final response = await _apiClient.put('/routes/$routeId', data: {
      'routeName': routeName,
      'origin': origin,
      'destination': destination,
      'distance': distance,
    });

    if (response.data['success']) {
      return RouteModel.fromJson(response.data['data']);
    }
    throw Exception(response.data['message'] ?? 'Failed to update route');
  }

  Future<bool> deleteRoute(String routeId) async {
    final response = await _apiClient.delete('/routes/$routeId');
    if (response.data['success']) {
      return true;
    }
    throw Exception(response.data['message'] ?? 'Failed to delete route');
  }

  Future<RouteModel> getRoute(String routeId) async {
    final response = await _apiClient.get('/routes/$routeId');
    if (response.data['success']) {
      return RouteModel.fromJson(response.data['data']);
    }
    throw Exception('Failed to fetch route details');
  }
}

// Provider for all routes (using existing allRoutesProvider from schedule_provider.dart for compatibility)
// No need to create a duplicate here - we'll use the existing one

// Provider for operator's routes
final operatorRoutesProvider = FutureProvider<List<RouteModel>>((ref) async {
  final repository = ref.watch(routeRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  
  if (user != null && user.value != null && user.value!.role == 'operator') {
    try {
      return await repository.getOperatorRoutes(user.value!.uid);
    } catch (e) {
      // If operator-specific API not implemented, return all routes
      return await repository.getAllRoutes();
    }
  }
  return [];
});

// Provider for creating a new route
final createRouteProvider = StateNotifierProvider<CreateRouteNotifier, AsyncValue<RouteModel?>>((ref) {
  return CreateRouteNotifier(ref.watch(routeRepositoryProvider));
});

class CreateRouteNotifier extends StateNotifier<AsyncValue<RouteModel?>> {
  final RouteRepository _repository;

  CreateRouteNotifier(this._repository) : super(const AsyncValue.data(null));

  Future<void> createRoute({
    required String routeName,
    required String origin,
    required String destination,
    required double distance,
    double? baseFare,
  }) async {
    state = const AsyncValue.loading();
    
    try {
      final route = await _repository.createRoute(
        routeName: routeName,
        origin: origin,
        destination: destination,
        distance: distance,
        // baseFare: baseFare,
      );
      state = AsyncValue.data(route);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  void resetState() {
    state = const AsyncValue.data(null);
  }
}

// Provider for updating a route
final updateRouteProvider = StateNotifierProvider<UpdateRouteNotifier, AsyncValue<RouteModel?>>((ref) {
  return UpdateRouteNotifier(ref.watch(routeRepositoryProvider));
});

class UpdateRouteNotifier extends StateNotifier<AsyncValue<RouteModel?>> {
  final RouteRepository _repository;

  UpdateRouteNotifier(this._repository) : super(const AsyncValue.data(null));

  Future<void> updateRoute({
    required String routeId,
    required String routeName,
    required String origin,
    required String destination,
    required double distance,
  }) async {
    state = const AsyncValue.loading();
    
    try {
      final route = await _repository.updateRoute(
        routeId: routeId,
        routeName: routeName,
        origin: origin,
        destination: destination,
        distance: distance,
      );
      state = AsyncValue.data(route);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  void resetState() {
    state = const AsyncValue.data(null);
  }
}

// Provider for deleting a route
final deleteRouteProvider = StateNotifierProvider<DeleteRouteNotifier, AsyncValue<bool?>>((ref) {
  return DeleteRouteNotifier(ref.watch(routeRepositoryProvider));
});

class DeleteRouteNotifier extends StateNotifier<AsyncValue<bool?>> {
  final RouteRepository _repository;

  DeleteRouteNotifier(this._repository) : super(const AsyncValue.data(null));

  Future<void> deleteRoute(String routeId) async {
    state = const AsyncValue.loading();
    
    try {
      final success = await _repository.deleteRoute(routeId);
      state = AsyncValue.data(success);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  void resetState() {
    state = const AsyncValue.data(null);
  }
}

// Provider for route details
final routeDetailsProvider = FutureProvider.family<RouteModel, String>((ref, routeId) async {
  final repository = ref.watch(routeRepositoryProvider);
  return await repository.getRoute(routeId);
});