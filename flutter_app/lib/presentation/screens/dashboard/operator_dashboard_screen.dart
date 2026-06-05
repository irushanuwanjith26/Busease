import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/schedule_provider.dart';

import 'manage_bookings_screen.dart';
import 'manage_schedules_screen.dart';
import 'manage_buses_screen.dart';
import 'manage_routes_screen.dart';
import 'manage_payments_screen.dart';
import 'notification_management_screen.dart';
import '../../../data/models/schedule_model.dart';
import '../../providers/notification_provider.dart';

class OperatorDashboardScreen extends ConsumerStatefulWidget {
  const OperatorDashboardScreen({super.key});

  @override
  ConsumerState<OperatorDashboardScreen> createState() =>
      _OperatorDashboardScreenState();
}

class _OperatorDashboardScreenState
    extends ConsumerState<OperatorDashboardScreen> {
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationNotifierProvider.notifier);
    });
  }

  // Handle logout with proper navigation like profile screen
  void _handleLogout(BuildContext context, WidgetRef ref) async {
    await ref.read(authProvider.notifier).logout();
    if (context.mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  // Show logout confirmation dialog
  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Logout',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _handleLogout(context, ref);
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedulesAsync = ref.watch(operatorSchedulesProvider);
    final analyticsAsync = ref.watch(operatorAnalyticsProvider);
    final user = ref.watch(currentUserProvider).value;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Operator Dashboard',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded,
                color: AppTheme.textPrimary),
            onPressed: () {
              actions: [
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const NotificationManagementScreen()),
                ),
              ];
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppTheme.textPrimary),
            onPressed: () {
              _showLogoutDialog();
            },
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: RefreshIndicator(
        onRefresh: () async {
          // Trigger refresh providers
          ref.refresh(operatorSchedulesProvider);
          ref.refresh(operatorAnalyticsProvider);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWelcomeHeader(user?.name ?? 'Operator'),
              const SizedBox(height: 24),

              analyticsAsync.when(
                data: (analytics) => analytics.isEmpty 
                  ? Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.info_outline, 
                            color: Colors.blue, size: 48),
                          const SizedBox(height: 16),
                          Text(
                            'No Data Available',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add some buses and create schedules to see your analytics.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: Colors.blue.shade600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _buildStatsGrid(Map<String, dynamic>.from(analytics)),
                loading: () => const Center(
                    child: LinearProgressIndicator(color: AppTheme.primaryColor)),
                error: (err, _) => Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.error_outline, 
                        color: AppTheme.errorColor, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        'Failed to Load Analytics',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.errorColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Error: ${err.toString()}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.errorColor,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () {
                          ref.invalidate(operatorAnalyticsProvider);
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Active Schedules',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ManageSchedulesScreen()),
                      );
                    },
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              schedulesAsync.when(
                data: (schedules) => _buildActiveSchedulesList(schedules),
                loading: () => const Center(
                    child: CircularProgressIndicator(
                        color: AppTheme.primaryColor)),
                error: (err, _) => Text('Error: $err'),
              ),

              const SizedBox(height: 80), // Bottom padding
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ManageSchedulesScreen()),
          );
        },
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text('New Schedule',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: Colors.white)),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              border: Border(
                  bottom: BorderSide(color: Colors.grey.withOpacity(0.1))),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.directions_bus_rounded,
                        size: 32, color: AppTheme.primaryColor),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'BusEase Operator',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildDrawerItem(Icons.dashboard_rounded, 'Dashboard', true,
              onTap: () => Navigator.pop(context)),
          _buildDrawerItem(Icons.directions_bus_outlined, 'Manage Buses', false,
              onTap: () {
            Navigator.pop(context);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ManageBusesScreen()));
          }),
          _buildDrawerItem(Icons.route_rounded, 'Manage Routes', false, onTap: () {
            Navigator.pop(context);
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ManageRoutesScreen()));
          }),
          _buildDrawerItem(Icons.calendar_today_rounded, 'Manage Schedules', false,
              onTap: () {
            Navigator.pop(context);
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ManageSchedulesScreen()));
          }),
          _buildDrawerItem(Icons.airplane_ticket_outlined, 'Manage Bookings', false,
              onTap: () {
            Navigator.pop(context);
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ManageBookingsScreen()));
          }),
          _buildDrawerItem(Icons.notifications_rounded, 'Manage Notifications', false,
              onTap: () {
            Navigator.pop(context);
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const NotificationManagementScreen()));
          }),
          _buildDrawerItem(Icons.payment_rounded, 'Manage Payments', false, onTap: () {
            Navigator.pop(context);
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ManagePaymentsScreen()));
          }),
          const Spacer(),
          const Divider(),
          _buildDrawerItem(Icons.logout_rounded, 'Logout', false, onTap: () {
            Navigator.pop(context); // Close drawer first
            _showLogoutDialog();
          }, color: AppTheme.errorColor),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String label, bool isActive,
      {VoidCallback? onTap, Color? color}) {
    final itemColor =
        color ?? (isActive ? AppTheme.primaryColor : AppTheme.textSecondary);
    return ListTile(
      leading: Icon(icon, color: itemColor),
      title: Text(
        label,
        style: GoogleFonts.inter(
          color: itemColor,
          fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isActive,
      selectedTileColor: AppTheme.primaryColor.withOpacity(0.05),
      onTap: onTap,
    );
  }

  Widget _buildWelcomeHeader(String name) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Welcome back,',
          style: GoogleFonts.inter(
            fontSize: 16,
            color: AppTheme.textSecondary,
          ),
        ),
        Text(
          name,
          style: GoogleFonts.outfit(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsGrid(Map<String, dynamic> analytics) {
    // Extract overview data if it exists, otherwise use the analytics directly
    final overview = analytics['overview'] as Map<String, dynamic>? ?? analytics;
    
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard(
          'Revenue',
          'LKR ${overview['totalRevenue'] ?? 0}',
          Icons.attach_money_rounded,
          Colors.blue,
        ),
        _buildStatCard(
          'Bookings',
          '${overview['totalBookings'] ?? 0}',
          Icons.confirmation_number_outlined,
          Colors.blue,
        ),
        _buildStatCard(
          'Buses',
          '${overview['totalBuses'] ?? 0}',
          Icons.directions_bus_outlined,
          Colors.blue,
        ),
        _buildStatCard(
          'Schedules',
          '${overview['totalSchedules'] ?? 0}',
          Icons.map_outlined,
          Colors.blue,
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSchedulesList(List<ScheduleModel> schedules) {
    if (schedules.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(Icons.calendar_today_outlined,
                size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No active schedules',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: schedules.length > 5 ? 5 : schedules.length, // Show max 5
      itemBuilder: (context, index) {
        final schedule = schedules[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.directions_bus_rounded,
                    color: AppTheme.primaryColor, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${schedule.route.origin} → ${schedule.route.destination}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('MMM dd, hh:mm a')
                          .format(schedule.departureTime),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${schedule.availableSeats} Seats',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: schedule.availableSeats > 5
                          ? Colors.green
                          : Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    schedule.status.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
