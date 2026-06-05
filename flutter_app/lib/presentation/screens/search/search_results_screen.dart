import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/schedule_provider.dart';
import '../../../data/models/schedule_model.dart';

class SearchResultsScreen extends ConsumerStatefulWidget {
  final String origin;
  final String destination;
  final DateTime date;

  const SearchResultsScreen({
    super.key,
    required this.origin,
    required this.destination,
    required this.date,
  });

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  String? _selectedBusType;
  RangeValues _priceRange = const RangeValues(0, 5000);
  String _sortBy = 'Price: Low to High';
  String? _timeOfDay;
  bool _showFilters = false;

  @override
  Widget build(BuildContext context) {
    // Parameters for API call
    final params = SearchParams(
      origin: widget.origin,
      destination: widget.destination,
      date: widget.date,
      busType: _selectedBusType == 'All' ? null : _selectedBusType,
      minPrice: _priceRange.start,
      maxPrice: _priceRange.end,
    );

    final schedulesAsync = ref.watch(searchSchedulesProvider(params));

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.origin} → ${widget.destination}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              DateFormat('MMM d, y').format(widget.date),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _showFilters
                  ? Icons.filter_alt_off_rounded
                  : Icons.filter_alt_rounded,
              color: AppTheme.primaryColor,
            ),
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_showFilters) _buildFilters(),
          Expanded(
            child: schedulesAsync.when(
              data: (schedules) {
                var filtered = _applyClientSideFilters(schedules);

                refresh() async => ref.refresh(searchSchedulesProvider(params).future);

                if (filtered.isEmpty) {
                  return _buildEmptyState(refresh);
                }

                return RefreshIndicator(
                  onRefresh: refresh,
                  color: AppTheme.primaryColor,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final schedule = filtered[index];
                      return _ScheduleCard(
                        schedule: schedule,
                        onTap: () {
                          Navigator.of(context).pushNamed(
                            '/seat-selection',
                            arguments: {'scheduleId': schedule.scheduleId},
                          );
                        },
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor),
              ),
              error: (err, stack) => Center(
                child: Text('Error: $err',
                    style: const TextStyle(color: AppTheme.errorColor)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<ScheduleModel> _applyClientSideFilters(List<ScheduleModel> schedules) {
    var filtered = List<ScheduleModel>.from(schedules);

    // Filter by Time of Day
    if (_timeOfDay != null) {
      filtered = filtered.where((s) {
        final hour = s.departureTime.hour;
        if (_timeOfDay == 'Morning') return hour >= 5 && hour < 12;
        if (_timeOfDay == 'Afternoon') return hour >= 12 && hour < 18;
        if (_timeOfDay == 'Night') return hour >= 18 || hour < 5;
        return true;
      }).toList();
    }

    // Sort
    filtered.sort((a, b) {
      if (_sortBy == 'Price: Low to High') {
        return a.pricePerSeat.compareTo(b.pricePerSeat);
      } else if (_sortBy == 'Price: High to Low') {
        return b.pricePerSeat.compareTo(a.pricePerSeat);
      }
      return 0;
    });

    return filtered;
  }

  Widget _buildEmptyState(Future<void> Function() onRefresh) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppTheme.primaryColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.directions_bus_outlined,
                          size: 48, color: Colors.grey.shade400),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No buses found',
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Try adjusting your filters or date',
                      style: GoogleFonts.inter(
                          fontSize: 14, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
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
        children: [
          Text('Bus Type', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'AC', 'Non-AC', 'Semi-Luxury', 'Luxury']
                  .map((type) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(type),
                          selected: _selectedBusType == type,
                          onSelected: (selected) => setState(
                              () => _selectedBusType = selected ? type : null),
                          backgroundColor: AppTheme.backgroundColor,
                          selectedColor: AppTheme.primaryColor.withOpacity(0.1),
                          labelStyle: TextStyle(
                            color: _selectedBusType == type
                                ? AppTheme.primaryColor
                                : AppTheme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: _selectedBusType == type
                                  ? AppTheme.primaryColor
                                  : Colors.grey.shade200,
                            ),
                          ),
                          showCheckmark: false,
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 20),
          Text('Time of Day', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['Morning', 'Afternoon', 'Night']
                  .map((time) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(time),
                          selected: _timeOfDay == time,
                          onSelected: (selected) => setState(
                              () => _timeOfDay = selected ? time : null),
                          backgroundColor: AppTheme.backgroundColor,
                          selectedColor: AppTheme.primaryColor.withOpacity(0.1),
                          labelStyle: TextStyle(
                            color: _timeOfDay == time
                                ? AppTheme.primaryColor
                                : AppTheme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: _timeOfDay == time
                                  ? AppTheme.primaryColor
                                  : Colors.grey.shade200,
                            ),
                          ),
                          showCheckmark: false,
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 20),
          Text('Price Range', style: Theme.of(context).textTheme.labelLarge),
          RangeSlider(
            values: _priceRange,
            min: 0,
            max: 5000,
            activeColor: AppTheme.primaryColor,
            labels: RangeLabels(
              'LKR ${_priceRange.start.round()}',
              'LKR ${_priceRange.end.round()}',
            ),
            onChanged: (values) => setState(() => _priceRange = values),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text('Sort by:', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sortBy,
                      isExpanded: true,
                      items: ['Price: Low to High', 'Price: High to Low']
                          .map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e,
                                  style:
                                      Theme.of(context).textTheme.bodyMedium)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _sortBy = v);
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final ScheduleModel schedule;
  final VoidCallback onTap;

  const _ScheduleCard({
    required this.schedule,
    required this.onTap,
  });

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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.companyName,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            schedule.bus.busType,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      Formatters.formatCurrency(schedule.pricePerSeat),
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _buildTimeColumn(
                        context, schedule.departureTime, 'Departure'),
                    Expanded(
                      child: Column(
                        children: [
                          Icon(Icons.arrow_forward_rounded,
                              color: Colors.grey.shade300),
                          Text(
                            Formatters.formatDuration(
                              schedule.arrivalTime
                                  .difference(schedule.departureTime),
                            ),
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    _buildTimeColumn(context, schedule.arrivalTime, 'Arrival',
                        alignRight: true),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.event_seat_rounded,
                            size: 16,
                            color: _getSeatColor(schedule.availableSeats)),
                        const SizedBox(width: 4),
                        Text(
                          '${schedule.availableSeats} seats left',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: _getSeatColor(schedule.availableSeats),
                          ),
                        ),
                      ],
                    ),
                    // Amenities
                    Row(
                      children: schedule.bus.amenities
                          .take(3)
                          .map((a) => Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Icon(_getAmenityIcon(a),
                                    size: 16, color: AppTheme.textSecondary),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _getSeatColor(int seats) {
    if (seats < 5) return AppTheme.errorColor;
    if (seats < 15) return AppTheme.accentColor;
    return AppTheme.secondaryColor;
  }

  IconData _getAmenityIcon(String label) {
    switch (label.toLowerCase()) {
      case 'wifi':
        return Icons.wifi_rounded;
      case 'ac':
        return Icons.ac_unit_rounded;
      case 'usb':
        return Icons.usb_rounded; // Assuming usb is available
      case 'water':
        return Icons.local_drink_rounded;
      default:
        return Icons.check_circle_outline_rounded;
    }
  }

  Widget _buildTimeColumn(BuildContext context, DateTime time, String label,
      {bool alignRight = false}) {
    return Column(
      crossAxisAlignment:
          alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat('hh:mm a').format(time),
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
