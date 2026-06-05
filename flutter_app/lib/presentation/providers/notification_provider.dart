import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/notification_service.dart';
import '../../core/constants/api_constants.dart';
import 'auth_provider.dart';

// Notification state
class NotificationState {
  final List<NotificationData> notifications;
  final bool isLoading;
  final String? error;
  final int unreadCount;

  NotificationState({
    this.notifications = const [],
    this.isLoading = false,
    this.error,
    this.unreadCount = 0,
  });

  NotificationState copyWith({
    List<NotificationData>? notifications,
    bool? isLoading,
    String? error,
    int? unreadCount,
  }) {
    return NotificationState(
      notifications: notifications ?? this.notifications,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

// Notification notifier
class NotificationNotifier extends StateNotifier<NotificationState> {
  final Ref ref;

  NotificationNotifier(this.ref) : super(NotificationState()) {
    _initialize();
  }

  Future<void> _initialize() async {
    state = state.copyWith(isLoading: true);

    try {
      // Initialize Firebase Messaging
      await NotificationService.initialize();

      // Get user's FCM token and save it to backend
      await _updateFCMToken();

      // Subscribe to relevant topics
      await _subscribeToTopics();

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> _updateFCMToken() async {
    try {
      final token = await NotificationService.getToken();
      if (token != null) {
        final apiClient = ref.read(apiClientProvider);
        await apiClient.put('/users/fcm-token', data: {'token': token});
        print('FCM Token updated on server');
      }
    } catch (e) {
      print('Error updating FCM token: $e');
    }
  }

  Future<void> _subscribeToTopics() async {
    try {
      final authState = ref.read(authProvider);
      if (authState.value != null) {
        // Subscribe to general notifications
        await NotificationService.subscribeToTopic('general');

        // Subscribe to role-specific topics
        if (authState.value?.role == 'operator') {
          await NotificationService.subscribeToTopic('operators');
        } else {
          await NotificationService.subscribeToTopic('passengers');
        }
      }
    } catch (e) {
      print('Error subscribing to topics: $e');
    }
  }

  Future<void> fetchNotifications() async {
    state = state.copyWith(isLoading: true);

    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.get('/notifications');

      if (response.data['success']) {
        final List notificationList = response.data['data'];
        final notifications = notificationList
            .map((json) => NotificationData.fromJson(json))
            .toList();

        final unreadCount = notifications.where((n) => !n.isRead).length;

        state = state.copyWith(
          notifications: notifications,
          unreadCount: unreadCount,
          isLoading: false,
        );
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      await apiClient.put('/notifications/$notificationId/read');

      // Update local state
      final updatedNotifications = state.notifications.map((n) {
        if (n.id == notificationId) {
          return n.copyWith(isRead: true);
        }
        return n;
      }).toList();

      final unreadCount = updatedNotifications.where((n) => !n.isRead).length;

      state = state.copyWith(
        notifications: updatedNotifications,
        unreadCount: unreadCount,
      );
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  Future<void> markAllAsRead() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      await apiClient.put('/notifications/mark-all-read');

      // Update local state
      final updatedNotifications = state.notifications.map((n) {
        return n.copyWith(isRead: true);
      }).toList();

      state = state.copyWith(
        notifications: updatedNotifications,
        unreadCount: 0,
      );
    } catch (e) {
      print('Error marking all notifications as read: $e');
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      await apiClient.delete('/notifications/$notificationId');

      // Update local state
      final updatedNotifications =
          state.notifications.where((n) => n.id != notificationId).toList();

      final unreadCount = updatedNotifications.where((n) => !n.isRead).length;

      state = state.copyWith(
        notifications: updatedNotifications,
        unreadCount: unreadCount,
      );
    } catch (e) {
      print('Error deleting notification: $e');
    }
  }

  // For operators to send custom notifications
  Future<bool> sendCustomNotification({
    required String title,
    required String body,
    required NotificationType type,
    String? scheduleId,
    List<String>? userIds,
    String? topic,
  }) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.post('/notifications/send', data: {
        'title': title,
        'body': body,
        'type': type.value,
        if (scheduleId != null) 'scheduleId': scheduleId,
        if (userIds != null) 'userIds': userIds,
        if (topic != null) 'topic': topic,
      });

      return response.data['success'] ?? false;
    } catch (e) {
      print('Error sending notification: $e');
      return false;
    }
  }
}

// Providers
final notificationNotifierProvider =
    StateNotifierProvider<NotificationNotifier, NotificationState>((ref) {
  return NotificationNotifier(ref);
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  return ref.watch(notificationNotifierProvider).unreadCount;
});

// For getting notification templates (for operators)
final notificationTemplatesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  try {
    final response = await apiClient.get('/notifications/templates');
    if (response.data['success']) {
      return List<Map<String, dynamic>>.from(response.data['data']);
    }
    return [];
  } catch (e) {
    return [];
  }
});
