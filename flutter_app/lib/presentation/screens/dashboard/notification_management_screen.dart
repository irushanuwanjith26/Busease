import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../providers/notification_provider.dart';
import '../../providers/schedule_provider.dart';
import '../../widgets/custom_text_field.dart';
import '../../../data/services/notification_service.dart';

class NotificationManagementScreen extends ConsumerStatefulWidget {
  const NotificationManagementScreen({super.key});

  @override
  ConsumerState<NotificationManagementScreen> createState() =>
      _NotificationManagementScreenState();
}

class _NotificationManagementScreenState
    extends ConsumerState<NotificationManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationNotifierProvider.notifier).fetchNotifications();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Notification Management',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.send_rounded),
              text: 'Send Notification',
            ),
            Tab(
              icon: Icon(Icons.history_rounded),
              text: 'History',
            ),
          ],
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _SendNotificationTab(),
          _NotificationHistoryTab(),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}

class _SendNotificationTab extends ConsumerStatefulWidget {
  const _SendNotificationTab();

  @override
  ConsumerState<_SendNotificationTab> createState() =>
      _SendNotificationTabState();
}

class _SendNotificationTabState extends ConsumerState<_SendNotificationTab> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  NotificationType _selectedType = NotificationType.general;
  String _selectedTarget = 'all'; // all, passengers, schedule_specific
  String? _selectedScheduleId;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(notificationTemplatesProvider);
    final schedulesAsync = ref.watch(operatorSchedulesProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quick templates
            templatesAsync.when(
              data: (templates) => templates.isNotEmpty
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Templates',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 100,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: templates.length,
                            itemBuilder: (context, index) {
                              final template = templates[index];
                              return _TemplateCard(
                                template: template,
                                onTap: () => _useTemplate(template),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    )
                  : const SizedBox.shrink(),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

            // Notification type
            Text(
              'Notification Type',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<NotificationType>(
              value: _selectedType,
              decoration: const InputDecoration(
                hintText: 'Select notification type',
              ),
              items: NotificationType.values.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Text(_getTypeDisplayName(type)),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedType = value!;
                });
              },
            ),

            const SizedBox(height: 16),

            // Target audience
            Text(
              'Target Audience',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedTarget,
              decoration: const InputDecoration(
                hintText: 'Select target audience',
              ),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All Users')),
                DropdownMenuItem(
                    value: 'passengers', child: Text('All Passengers')),
                DropdownMenuItem(
                    value: 'schedule_specific',
                    child: Text('Specific Schedule')),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedTarget = value!;
                  if (value != 'schedule_specific') {
                    _selectedScheduleId = null;
                  }
                });
              },
            ),

            if (_selectedTarget == 'schedule_specific') ...[
              const SizedBox(height: 16),
              Text(
                'Select Schedule',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              schedulesAsync.when(
                data: (schedules) => DropdownButtonFormField<String>(
                  value: _selectedScheduleId,
                  decoration: const InputDecoration(
                    hintText: 'Select a schedule',
                  ),
                  items: schedules.map((schedule) {
                    return DropdownMenuItem(
                      value: schedule.scheduleId,
                      child: Text(
                        '${schedule.route.origin} → ${schedule.route.destination}',
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedScheduleId = value;
                    });
                  },
                ),
                loading: () => const CircularProgressIndicator(),
                error: (_, __) => const Text('Error loading schedules'),
              ),
            ],

            const SizedBox(height: 16),

            // Title
            CustomTextField(
              controller: _titleController,
              hint: 'Notification title',
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Title is required';
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            // Body
            CustomTextField(
              controller: _bodyController,
              hint: 'Notification message',
              maxLines: 4,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Message is required';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            // Send button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _sendNotification,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Send Notification'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getTypeDisplayName(NotificationType type) {
    switch (type) {
      case NotificationType.bookingConfirmation:
        return 'Booking Confirmation';
      case NotificationType.scheduleDelay:
        return 'Schedule Delay';
      case NotificationType.scheduleCancellation:
        return 'Schedule Cancellation';
      case NotificationType.paymentSuccess:
        return 'Payment Success';
      case NotificationType.paymentFailed:
        return 'Payment Failed';
      case NotificationType.general:
        return 'General';
    }
  }

  void _useTemplate(Map<String, dynamic> template) {
    setState(() {
      _titleController.text = template['title'] ?? '';
      _bodyController.text = template['body'] ?? '';
      if (template['type'] != null) {
        _selectedType = NotificationType.values.firstWhere(
          (t) => t.value == template['type'],
          orElse: () => NotificationType.general,
        );
      }
    });
  }

  Future<void> _sendNotification() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedTarget == 'schedule_specific' && _selectedScheduleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a schedule')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final notifier = ref.read(notificationNotifierProvider.notifier);

      String? topic;
      String? scheduleId;

      switch (_selectedTarget) {
        case 'all':
          topic = 'general';
          break;
        case 'passengers':
          topic = 'passengers';
          break;
        case 'schedule_specific':
          scheduleId = _selectedScheduleId;
          break;
      }

      final success = await notifier.sendCustomNotification(
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        type: _selectedType,
        scheduleId: scheduleId,
        topic: topic,
      );

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification sent successfully!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        _clearForm();
      } else {
        throw Exception('Failed to send notification');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send notification: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _clearForm() {
    _titleController.clear();
    _bodyController.clear();
    setState(() {
      _selectedType = NotificationType.general;
      _selectedTarget = 'all';
      _selectedScheduleId = null;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }
}

class _TemplateCard extends StatelessWidget {
  final Map<String, dynamic> template;
  final VoidCallback onTap;

  const _TemplateCard({
    required this.template,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              template['title'] ?? 'Template',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                template['body'] ?? 'Template body...',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationHistoryTab extends ConsumerWidget {
  const _NotificationHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationState = ref.watch(notificationNotifierProvider);

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(notificationNotifierProvider.notifier).fetchNotifications(),
      child: notificationState.isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            )
          : notificationState.notifications.isEmpty
              ? CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.notifications_none_rounded,
                              size: 64,
                              color: AppTheme.textSecondary,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No notifications sent yet',
                              style: TextStyle(
                                fontSize: 16,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: notificationState.notifications.length,
                  itemBuilder: (context, index) {
                    final notification = notificationState.notifications[index];
                    return _NotificationHistoryCard(notification: notification);
                  },
                ),
    );
  }
}

class _NotificationHistoryCard extends StatelessWidget {
  final NotificationData notification;

  const _NotificationHistoryCard({required this.notification});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getTypeColor(notification.type),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  notification.type.value,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            notification.body,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            'Sent ${_formatDateTime(notification.createdAt)}',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Color _getTypeColor(NotificationType type) {
    switch (type) {
      case NotificationType.bookingConfirmation:
        return AppTheme.successColor;
      case NotificationType.scheduleDelay:
        return Colors.orange;
      case NotificationType.scheduleCancellation:
        return AppTheme.errorColor;
      case NotificationType.paymentSuccess:
        return AppTheme.successColor;
      case NotificationType.paymentFailed:
        return AppTheme.errorColor;
      case NotificationType.general:
        return AppTheme.primaryColor;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minutes ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}
