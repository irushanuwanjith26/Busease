import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../models/schedule_model.dart';
import '../datasources/remote/api_client.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_constants.dart';

class ScheduleRepositoryImpl implements ScheduleRepository {
  final ApiClient _apiClient;

  ScheduleRepositoryImpl(this._apiClient);

  @override
  Future<List<ScheduleModel>> searchSchedules({
    required String origin,
    required String destination,
    required DateTime date,
    String? busType,
    double? minPrice,
    double? maxPrice,
  }) async {
    try {
      final response = await _apiClient.get(ApiConstants.searchSchedules, queryParameters: {
        'origin': origin,
        'destination': destination,
        'date': DateFormat('yyyy-MM-dd').format(date),
        if (busType != null) 'busType': busType,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
      });

      if (response.data['success']) {
        return (response.data['data'] as List)
            .map((json) => ScheduleModel.fromJson(json))
            .toList();
      }
      return [];
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<ScheduleModel> getScheduleDetails(String scheduleId) async {
    try {
      // Direct Firestore Implementation
      final db = FirebaseFirestore.instance;
      
      // 1. Get Schedule
      final scheduleDoc = await db.collection('schedules').doc(scheduleId).get();
      if (!scheduleDoc.exists) throw Exception('Schedule not found');
      final scheduleData = scheduleDoc.data()!;
      
      // 2. Get Bus (for seat layout)
      final busId = scheduleData['busId'];
      final busDoc = await db.collection('buses').doc(busId).get();
      if (!busDoc.exists) throw Exception('Bus not found');
      final busData = busDoc.data()!;
      
      // 3. Get Route
      final routeId = scheduleData['routeId'];
      final routeDoc = await db.collection('routes').doc(routeId).get();
      final routeData = routeDoc.exists ? routeDoc.data()! : <String, dynamic>{};

      // 4. Get Operator
      final operatorId = scheduleData['operatorId'];
      final operatorDoc = await db.collection('operators').doc(operatorId).get();
      final operatorData = operatorDoc.exists ? operatorDoc.data()! : <String, dynamic>{};
      
      // 5. Get Seats Status
      final seatsSnapshot = await db
          .collection('seats')
          .where('scheduleId', isEqualTo: scheduleId)
          .get();
      
      final seatsStatus = {
        for (var doc in seatsSnapshot.docs) 
          doc.data()['seatNumber']: doc.data()['status']
      };
      
      // 6. Merge Layout with Status
      final List<dynamic> seats = (busData['seatLayout']['seats'] as List).map((seat) {
        final seatNumber = seat['seatNumber'];
        return {
          ...seat,
          'status': seatsStatus[seatNumber] ?? 'available',
        };
      }).toList();
      
      final seatLayout = {
        ...busData['seatLayout'],
        'seats': seats,
      };

      // Map to JSON for Model
      return ScheduleModel.fromJson({
         'scheduleId': scheduleDoc.id,
         'route': {
           'routeId': routeDoc.id,
           'routeName': routeData['routeName'],
           'origin': routeData['origin'],
           'destination': routeData['destination'],
           'distance': routeData['distance'],
         },
         'bus': {
           'busId': busDoc.id,
           'busNumber': busData['busNumber'],
           'busType': busData['busType'],
           'totalSeats': busData['totalSeats'],
           'amenities': busData['amenities'] ?? [],
           'seatLayout': seatLayout, // Use the merged layout
         },
         'operator': {
           'operatorId': operatorDoc.id,
           'companyName': operatorData['companyName'],
         },
         'departureTime': (scheduleData['departureTime'] as Timestamp).toDate().toIso8601String(),
         'arrivalTime': (scheduleData['arrivalTime'] as Timestamp).toDate().toIso8601String(),
         'pricePerSeat': scheduleData['pricePerSeat'],
         'availableSeats': scheduleData['availableSeats'],
         'status': scheduleData['status'],
      });
    } catch (e) {
      rethrow;
    }
  }
}
