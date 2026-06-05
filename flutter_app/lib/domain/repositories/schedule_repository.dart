import '../../data/models/schedule_model.dart';

abstract class ScheduleRepository {
  Future<List<ScheduleModel>> searchSchedules({
    required String origin,
    required String destination,
    required DateTime date,
    String? busType,
    double? minPrice,
    double? maxPrice,
  });

  Future<ScheduleModel> getScheduleDetails(String scheduleId);
}
