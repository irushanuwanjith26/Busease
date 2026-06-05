import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/bus_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class ManageSchedulesScreen extends ConsumerStatefulWidget {
  const ManageSchedulesScreen({super.key});

  @override
  ConsumerState<ManageSchedulesScreen> createState() =>
      _ManageSchedulesScreenState();
}

class _ManageSchedulesScreenState extends ConsumerState<ManageSchedulesScreen> {
  final _searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final schedulesAsync = ref.watch(operatorSchedulesProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Schedules',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddScheduleDialog(context),
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text('Add Schedule',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: Colors.white)),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: CustomTextField(
              controller: _searchController,
              hint: 'Search routes...',
              prefixIcon: Icons.search_rounded,
              onChanged: (val) {
                setState(() {}); // Simple Client-side filtering trigger
              },
            ),
          ),

          Expanded(
            child: schedulesAsync.when(
              data: (schedules) {
                final filtered = schedules.where((s) {
                  final query = _searchController.text.toLowerCase();
                  return s.route.origin.toLowerCase().contains(query) ||
                      s.route.destination.toLowerCase().contains(query);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.calendar_today_outlined,
                            size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text(
                          'No schedules found',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(operatorSchedulesProvider);
                  },
                  color: AppTheme.primaryColor,
                  child: ListView.builder(
                    padding:
                        const EdgeInsets.only(left: 16, right: 16, bottom: 80),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final schedule = filtered[index];
                      return _ScheduleCard(
                        schedule: schedule,
                        onDelete: () =>
                            _confirmDelete(context, schedule.scheduleId),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primaryColor)),
              error: (err, _) => Center(
                  child: Text('Error: $err',
                      style: const TextStyle(color: AppTheme.errorColor))),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddScheduleDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddScheduleSheet(),
    );
  }

  void _confirmDelete(BuildContext context, String scheduleId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Schedule?'),
        content: const Text(
            'This action cannot be undone. Any active bookings will be affected.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              // TODO: Implement delete logic in provider
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Delete feature coming soon')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final dynamic schedule; // Using dynamic for now to match model structure
  final VoidCallback onDelete;

  const _ScheduleCard({required this.schedule, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${schedule.route.origin} → ${schedule.route.destination}',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Bus: ${schedule.bus.busNumber}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppTheme.errorColor),
                  onPressed: onDelete,
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInfoItem(Icons.calendar_today_rounded,
                    Formatters.formatDate(schedule.departureTime)),
                _buildInfoItem(Icons.access_time_rounded,
                    Formatters.formatTime(schedule.departureTime)),
                Text(
                  'LKR ${schedule.pricePerSeat}',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class AddScheduleSheet extends ConsumerStatefulWidget {
  const AddScheduleSheet({super.key});

  @override
  ConsumerState<AddScheduleSheet> createState() => _AddScheduleSheetState();
}

class _AddScheduleSheetState extends ConsumerState<AddScheduleSheet> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedRouteId;
  String? _selectedBusId;
  DateTime _departureTime = DateTime.now().add(const Duration(hours: 1));
  DateTime _arrivalTime = DateTime.now().add(const Duration(hours: 3));
  final _priceController = TextEditingController();
  final _availableSeatsController = TextEditingController();
  String _status = 'scheduled';
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(allRoutesProvider);
    final busesAsync = ref.watch(operatorBusesProvider);
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, keyboardHeight + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header - Fixed at top
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Add New Schedule',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Scrollable content
            Flexible(
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Route Dropdown
                      routesAsync.when(
                        data: (routes) => DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                            labelText: 'Route',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                          items: routes.map<DropdownMenuItem<String>>((r) {
                            // Convert to dynamic to handle all types safely
                            final route = r as dynamic;
                            String? routeId;
                            String origin = 'Unknown';
                            String destination = 'Unknown';
                            
                            // Try different ways to access the data
                            try {
                              // First try as RouteModel properties
                              routeId = route.routeId?.toString();
                              origin = route.origin?.toString() ?? 'Unknown';
                              destination = route.destination?.toString() ?? 'Unknown';
                            } catch (e) {
                              // If that fails, try as Map
                              try {
                                routeId = route['routeId']?.toString();
                                origin = route['origin']?.toString() ?? 'Unknown';
                                destination = route['destination']?.toString() ?? 'Unknown';
                              } catch (e) {
                                // If all else fails, use defaults
                                routeId = null;
                                origin = 'Unknown';
                                destination = 'Unknown';
                              }
                            }
                            
                            return DropdownMenuItem(
                                value: (routeId != null && routeId.isNotEmpty) ? routeId : null,
                                child: Text('$origin - $destination'));
                          }).toList(),
                          onChanged: (v) => setState(() => _selectedRouteId = v),
                          validator: (v) => v == null ? 'Required' : null,
                        ),
                        loading: () => const LinearProgressIndicator(),
                        error: (e, s) => Text('Error loading routes: $e',
                            style: const TextStyle(color: AppTheme.errorColor)),
                      ),
                      const SizedBox(height: 16),

                      // Bus Dropdown
                      busesAsync.when(
                        data: (buses) => DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                            labelText: 'Bus',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                          items: buses.map<DropdownMenuItem<String>>((b) {
                            // Convert to dynamic to handle all types safely
                            final bus = b as dynamic;
                            String? busId;
                            String busNumber = 'Unknown';
                            String busType = 'Unknown';
                            
                            // Try different ways to access the data
                            try {
                              // First try as BusModel properties
                              busId = bus.busId?.toString();
                              busNumber = bus.busNumber?.toString() ?? 'Unknown';
                              busType = bus.busType?.toString() ?? 'Unknown';
                            } catch (e) {
                              // If that fails, try as Map
                              try {
                                busId = bus['busId']?.toString();
                                busNumber = bus['busNumber']?.toString() ?? 'Unknown';
                                busType = bus['busType']?.toString() ?? 'Unknown';
                              } catch (e) {
                                // If all else fails, use defaults
                                busId = null;
                                busNumber = 'Unknown';
                                busType = 'Unknown';
                              }
                            }
                            
                            return DropdownMenuItem(
                                value: (busId != null && busId.isNotEmpty) ? busId : null,
                                child: Text('$busNumber ($busType)'));
                          }).toList(),
                          onChanged: (v) {
                            setState(() => _selectedBusId = v);
                            // Auto-populate available seats from selected bus
                            if (v != null) {
                              final selectedBus = buses.cast<dynamic>().firstWhereOrNull((b) {
                                final bus = b as dynamic;
                                try {
                                  return bus.busId?.toString() == v;
                                } catch (e) {
                                  try {
                                    return bus['busId']?.toString() == v;
                                  } catch (e2) {
                                    return false;
                                  }
                                }
                              });
                              
                              if (selectedBus != null) {
                                final bus = selectedBus as dynamic;
                                int? totalSeats;
                                try {
                                  totalSeats = bus.totalSeats?.toInt();
                                } catch (e) {
                                  try {
                                    totalSeats = bus['totalSeats']?.toInt();
                                  } catch (e2) {
                                    totalSeats = null;
                                  }
                                }
                                
                                if (totalSeats != null) {
                                  _availableSeatsController.text = totalSeats.toString();
                                }
                              }
                            }
                          },
                          validator: (v) => v == null ? 'Required' : null,
                        ),
                        loading: () => const LinearProgressIndicator(),
                        error: (e, s) => Text('Error loading buses: $e',
                            style: const TextStyle(color: AppTheme.errorColor)),
                      ),
                      const SizedBox(height: 16),

                      // Departure Date & Time Picker
                      InkWell(
                        onTap: () async {
                          final date = await showDatePicker(
                              context: context,
                              initialDate: _departureTime,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 90)));
                          if (date != null && mounted) {
                            final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(_departureTime));
                            if (time != null) {
                              setState(() {
                                _departureTime = DateTime(date.year, date.month, date.day,
                                    time.hour, time.minute);
                                // Auto-set arrival time to 2 hours after departure
                                _arrivalTime = _departureTime.add(const Duration(hours: 2));
                              });
                            }
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Departure: ${DateFormat('MMM dd, yyyy HH:mm').format(_departureTime)}',
                                style: GoogleFonts.inter(fontSize: 16),
                              ),
                              const Icon(Icons.schedule_rounded, color: AppTheme.primaryColor),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Arrival Date & Time Picker
                      InkWell(
                        onTap: () async {
                          final date = await showDatePicker(
                              context: context,
                              initialDate: _arrivalTime,
                              firstDate: _departureTime,
                              lastDate: DateTime.now().add(const Duration(days: 90)));
                          if (date != null && mounted) {
                            final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(_arrivalTime));
                            if (time != null) {
                              final newArrival = DateTime(date.year, date.month, date.day,
                                  time.hour, time.minute);
                              if (newArrival.isAfter(_departureTime)) {
                                setState(() {
                                  _arrivalTime = newArrival;
                                });
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Arrival time must be after departure time')),
                                );
                              }
                            }
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Arrival: ${DateFormat('MMM dd, yyyy HH:mm').format(_arrivalTime)}',
                                style: GoogleFonts.inter(fontSize: 16),
                              ),
                              const Icon(Icons.flag_rounded, color: AppTheme.secondaryColor),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      CustomTextField(
                        controller: _priceController,
                        label: 'Price per Seat (LKR)',
                        hint: '1500.00',
                        prefixIcon: Icons.attach_money_rounded,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Price is required';
                          final price = double.tryParse(v);
                          if (price == null) return 'Enter valid price';
                          if (price <= 0) return 'Price must be greater than 0';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      CustomTextField(
                        controller: _availableSeatsController,
                        label: 'Available Seats',
                        hint: '32',
                        prefixIcon: Icons.event_seat_rounded,
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Available seats is required';
                          final seats = int.tryParse(v);
                          if (seats == null) return 'Enter valid number';
                          if (seats <= 0) return 'Seats must be greater than 0';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                 
                      CustomButton(
                        text: 'Create Schedule',
                        isLoading: _isLoading,
                        onPressed: () async {
                          if (_formKey.currentState!.validate() &&
                              _selectedRouteId != null &&
                              _selectedBusId != null) {
                            setState(() => _isLoading = true);
                            try {
                              // Create schedule data
                              final scheduleData = {
                                'routeId': _selectedRouteId!,
                                'busId': _selectedBusId!,
                                'departureTime': _departureTime.toIso8601String(),
                                'arrivalTime': _arrivalTime.toIso8601String(),
                                'pricePerSeat': double.parse(_priceController.text),
                                'availableSeats': int.parse(_availableSeatsController.text),
                                'status': _status,
                              };

                              // Call API to create schedule
                              final success = await ref.read(createScheduleProvider(scheduleData).future);
                              
                              if (success && mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Schedule created successfully!')),
                                );
                                // Refresh schedules list
                                ref.invalidate(operatorSchedulesProvider);
                              } else if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Failed to create schedule')),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Failed: ${e.toString()}')),
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _isLoading = false);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    _availableSeatsController.dispose();
    super.dispose();
  }
}
