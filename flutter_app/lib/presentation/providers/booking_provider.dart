import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/booking_repository.dart';
import '../../data/repositories/booking_repository_impl.dart';
import '../../data/models/booking_model.dart';
import 'auth_provider.dart';
import '../../core/constants/api_constants.dart';

final seatsStreamProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>(
        (ref, scheduleId) async* {
  final apiClient = ref.watch(apiClientProvider);
  
  // Poll the API every few seconds to get real-time seat updates
  while (true) {
    try {
      final response = await apiClient.get('/schedules/$scheduleId');
      
      if (response.data['success']) {
        final data = response.data['data'];
        final bus = data['bus'];
        final seatLayout = bus?['seatLayout'];
        final seats = seatLayout?['seats'] as List? ?? [];
        
        // Convert to the format expected by the UI
        final seatList = seats.map((seat) => {
          'seatNumber': seat['seatNumber'] ?? '',
          'status': seat['status'] ?? 'available',
          'position': seat['position'],
          'type': seat['type'],
          'column': seat['column'],
          'row': seat['row'],
          'isAvailable': seat['isAvailable'] ?? true,
        }).toList();
        
        yield List<Map<String, dynamic>>.from(seatList);
      } else {
        yield <Map<String, dynamic>>[];
      }
    } catch (e) {
      print('Error fetching seats: $e');
      yield <Map<String, dynamic>>[];
    }
    
    // Wait 3 seconds before next poll
    await Future.delayed(const Duration(seconds: 3));
  }
});

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepositoryImpl(ref.watch(apiClientProvider));
});

class BookingState {
  final bool isLoading;
  final String? error;
  final List<String> selectedSeats;
  final BookingModel? currentBooking;
  final List<BookingModel> userBookings;

  BookingState({
    this.isLoading = false,
    this.error,
    this.selectedSeats = const [],
    this.currentBooking,
    this.userBookings = const [],
  });

  BookingState copyWith({
    bool? isLoading,
    String? error,
    List<String>? selectedSeats,
    BookingModel? currentBooking,
    List<BookingModel>? userBookings,
  }) {
    return BookingState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      selectedSeats: selectedSeats ?? this.selectedSeats,
      currentBooking: currentBooking ?? this.currentBooking,
      userBookings: userBookings ?? this.userBookings,
    );
  }
}

class BookingNotifier extends StateNotifier<BookingState> {
  final BookingRepository _repository;

  BookingNotifier(this._repository) : super(BookingState());

  void toggleSeat(String seatNumber) {
    final seats = List<String>.from(state.selectedSeats);
    if (seats.contains(seatNumber)) {
      seats.remove(seatNumber);
    } else {
      seats.add(seatNumber);
    }
    state = state.copyWith(selectedSeats: seats);
  }

  Future<bool> lockSeats(String scheduleId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _repository.lockSeats(
        scheduleId: scheduleId,
        seatNumbers: state.selectedSeats,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> createBooking({
    required String scheduleId,
    required Map<String, dynamic> passengerDetails,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final booking = await _repository.createBooking(
        scheduleId: scheduleId,
        seatNumbers: state.selectedSeats,
        passengerDetails: passengerDetails,
      );
      state = state.copyWith(isLoading: false, currentBooking: booking);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> fetchUserBookings(String userId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final bookings = await _repository.getUserBookings(userId);
      state = state.copyWith(isLoading: false, userBookings: bookings);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Method to refresh bookings after operations like cancellation
  Future<void> refreshUserBookings(String userId) async {
    try {
      final bookings = await _repository.getUserBookings(userId);
      state = state.copyWith(userBookings: bookings);
    } catch (e) {
      // Handle error silently for refresh operations
      print('Error refreshing bookings: $e');
    }
  }

  Future<bool> cancelBooking(String bookingId, String reason) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // Capture the result which contains refundAmount
      final result = await _repository.cancelBooking(bookingId, reason);
      final refundAmount = (result['refundAmount'] as num?)?.toDouble() ?? 0.0;
      
      // Update local state immediately
      final updatedBookings = state.userBookings.map((b) {
        if (b.bookingId == bookingId) {
          // Reconstruct booking with updated status and refund amount
          return BookingModel(
            bookingId: b.bookingId,
            ticketNumber: b.ticketNumber,
            busNumber: b.busNumber,
            scheduleId: b.scheduleId,
            seatNumbers: b.seatNumbers,
            totalAmount: b.totalAmount,
            status: 'cancelled',
            bookedAt: b.bookedAt,
            travelDate: b.travelDate,
            origin: b.origin,
            destination: b.destination,
            passengerDetails: b.passengerDetails,
            refundAmount: refundAmount,
          );
        }
        return b;
      }).toList();

      // Also update currentBooking if it matches the cancelled booking
      BookingModel? updatedCurrentBooking = state.currentBooking;
      if (state.currentBooking?.bookingId == bookingId) {
        updatedCurrentBooking = BookingModel(
          bookingId: state.currentBooking!.bookingId,
          ticketNumber: state.currentBooking!.ticketNumber,
          busNumber: state.currentBooking!.busNumber,
          scheduleId: state.currentBooking!.scheduleId,
          seatNumbers: state.currentBooking!.seatNumbers,
          totalAmount: state.currentBooking!.totalAmount,
          status: 'cancelled',
          bookedAt: state.currentBooking!.bookedAt,
          travelDate: state.currentBooking!.travelDate,
          origin: state.currentBooking!.origin,
          destination: state.currentBooking!.destination,
          passengerDetails: state.currentBooking!.passengerDetails,
          refundAmount: refundAmount,
        );
      }

      state = state.copyWith(
        isLoading: false, 
        userBookings: updatedBookings,
        currentBooking: updatedCurrentBooking,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }
  }

final bookingNotifierProvider =
    StateNotifierProvider<BookingNotifier, BookingState>((ref) {
  return BookingNotifier(ref.watch(bookingRepositoryProvider));
});
final operatorBookingsProvider =
    FutureProvider<List<BookingModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get(ApiConstants.operatorBookings);
    if (response.data['success']) {
      final List data = response.data['data'];
      return data.map((json) => BookingModel.fromJson(json)).toList();
    }
    return [];
  } catch (e) {
    return [];
  }
});

final scheduleBookingsProvider =
    FutureProvider.family<List<BookingModel>, String>((ref, scheduleId) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get(ApiConstants.scheduleBookings(scheduleId));
    if (response.data['success']) {
      final List data = response.data['data'];
      return data.map((json) => BookingModel.fromJson(json)).toList();
    }
    return [];
  } catch (e) {
    return [];
  }
});
