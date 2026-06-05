import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/booking_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/custom_button.dart';

class SeatSelectionScreen extends ConsumerStatefulWidget {
  final String scheduleId;

  const SeatSelectionScreen({
    super.key,
    required this.scheduleId,
  });

  @override
  ConsumerState<SeatSelectionScreen> createState() =>
      _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends ConsumerState<SeatSelectionScreen> {
  void _toggleSeat(String seatNumber, String status) {
    if (status == 'available') {
      ref.read(bookingNotifierProvider.notifier).toggleSeat(seatNumber);
    }
  }

  Future<void> _lockAndProceed(double pricePerSeat) async {
    final selectedSeats = ref.read(bookingNotifierProvider).selectedSeats;

    if (selectedSeats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one seat'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final success = await ref
        .read(bookingNotifierProvider.notifier)
        .lockSeats(widget.scheduleId);

    if (success && mounted) {
      Navigator.of(context).pushNamed(
        '/passenger-details',
        arguments: {
          'scheduleId': widget.scheduleId,
          'seatNumbers': selectedSeats,
          'totalAmount': selectedSeats.length * pricePerSeat,
        },
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ref.read(bookingNotifierProvider).error ??
              'Failed to lock seats'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Color _getSeatColor(String status, bool isSelected) {
    if (isSelected) return AppTheme.primaryColor;
    switch (status) {
      case 'available':
        return Colors.white;
      case 'booked':
        return Colors.grey.shade200;
      case 'locked':
        return Colors.orange.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  Color _getSeatBorderColor(String status, bool isSelected) {
    if (isSelected) return AppTheme.primaryColor;
    switch (status) {
      case 'available':
        return Colors.grey.shade400;
      case 'booked':
        return Colors.grey.shade400;
      case 'locked':
        return Colors.orange.shade400;
      default:
        return Colors.grey.shade300;
    }
  }

  Widget _buildSeat({
    required String seatNumber,
    required String status,
    required bool isSelected,
    required VoidCallback? onTap,
  }) {
    final isBooked = status == 'booked';
    final isLocked = status == 'locked';
    final isUnavailable = isBooked || isLocked;

    Widget seatContent = Container(
      width: 48,
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: _getSeatColor(status, isSelected),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _getSeatBorderColor(status, isSelected),
          width: 1.5,
        ),
        boxShadow: (!isUnavailable)
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                )
              ]
            : null,
      ),
      child: isBooked
          ? // Booked: show an X icon
          const Center(
              child: Icon(Icons.close_rounded, size: 20, color: Colors.grey),
            )
          : isLocked
              ? // Locked: show a lock icon
              Center(
                  child: Icon(Icons.lock_rounded,
                      size: 16, color: Colors.orange.shade700),
                )
              : // Available or selected: show seat number
              Center(
                  child: Text(
                    seatNumber,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                ),
    );

    // Wrap in opacity for booked/locked to make them clearly muted
    if (isUnavailable) {
      seatContent = Opacity(opacity: 0.55, child: seatContent);
    }

    return IgnorePointer(
      ignoring: isUnavailable,
      child: GestureDetector(
        onTap: onTap,
        child: seatContent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheduleAsync = ref.watch(scheduleDetailsProvider(widget.scheduleId));
    final seatsAsync = ref.watch(seatsStreamProvider(widget.scheduleId));
    final bookingState = ref.watch(bookingNotifierProvider);

    return scheduleAsync.when(
      data: (schedule) {
        final pricePerSeat = schedule.pricePerSeat;
        final totalPrice = bookingState.selectedSeats.length * pricePerSeat;

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: AppBar(
            title: Text(
              'Select Seats',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            centerTitle: true,
            backgroundColor: AppTheme.surfaceColor,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: AppTheme.textPrimary),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: Column(
            children: [
              // Legend
              Container(
                color: AppTheme.surfaceColor,
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildLegendItem(
                      'Available',
                      Colors.white,
                      borderColor: Colors.grey.shade400,
                    ),
                    _buildLegendItem(
                      'Selected',
                      AppTheme.primaryColor,
                    ),
                    _buildLegendItem(
                      'Booked',
                      Colors.grey.shade200,
                      borderColor: Colors.grey.shade400,
                      icon: const Icon(Icons.close_rounded,
                          size: 12, color: Colors.grey),
                    ),
                    _buildLegendItem(
                      'Locked',
                      Colors.orange.shade100,
                      borderColor: Colors.orange.shade400,
                      icon: Icon(Icons.lock_rounded,
                          size: 11, color: Colors.orange.shade700),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: seatsAsync.when(
                  data: (realTimeSeats) {
                    // seatLayout is {rows: int, columns: int, seats: [flat list]}
                    // We build a row-based structure from the flat seats list.
                    final rawLayout = schedule.bus.seatLayout;
                    final rowLayout = _buildRowLayout(rawLayout, realTimeSeats);

                    // Check if we have valid seat layout data
                    if (rowLayout.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.event_seat_outlined,
                                size: 64,
                                color: AppTheme.textSecondary,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'Seat Layout Not Available',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Please contact the operator to book seats for this bus.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          // Driver Indicator
                          Container(
                            margin: const EdgeInsets.only(bottom: 32),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Driver Side',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),

                          // Seat Grid
                          Column(
                            children: rowLayout.map((seatsInRow) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: seatsInRow.map((seatInfo) {
                                    if (seatInfo['type'] == 'aisle') {
                                      return const SizedBox(width: 48);
                                    }

                                    final seatNumber =
                                        seatInfo['seatNumber'] as String;
                                    final status =
                                        seatInfo['status'] as String? ??
                                            'available';
                                    return _buildSeat(
                                      seatNumber: seatNumber,
                                      status: status,
                                      isSelected: bookingState.selectedSeats
                                          .contains(seatNumber),
                                      onTap: () =>
                                          _toggleSeat(seatNumber, status),
                                    );
                                  }).toList(),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  },
                  loading: () => const Center(
                      child: CircularProgressIndicator(
                          color: AppTheme.primaryColor)),
                  error: (err, _) => const Center(
                      child: Text('Error loading seats',
                          style: TextStyle(color: AppTheme.errorColor))),
                ),
              ),

              // Bottom Bar
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${bookingState.selectedSeats.length} Seats Selected',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppTheme.textSecondary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              Formatters.formatCurrency(totalPrice),
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    color: AppTheme.primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: CustomButton(
                          text: 'Proceed',
                          onPressed: bookingState.isLoading
                              ? null
                              : () => _lockAndProceed(pricePerSeat),
                          isLoading: bookingState.isLoading,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor))),
      error: (err, _) => Scaffold(body: Center(child: Text('Error: $err'))),
    );
  }

  /// Converts flat seat data {rows: int, columns: int, seats: [...]}
  /// into a list of rows, each row being a list of seat maps with status.
  List<List<Map<String, dynamic>>> _buildRowLayout(
    Map<String, dynamic> rawLayout,
    List<Map<String, dynamic>> realTimeSeats,
  ) {
    final numRows = (rawLayout['rows'] as num?)?.toInt() ?? (rawLayout['totalRows'] as num?)?.toInt() ?? 0;
    final numCols = (rawLayout['columns'] as num?)?.toInt() ?? (rawLayout['totalColumns'] as num?)?.toInt() ?? 0;
    final flatSeats = List<Map<String, dynamic>>.from(
      (rawLayout['seats'] as List?)?.map((s) => Map<String, dynamic>.from(s)) ??
          [],
    );

    // Return empty layout if no seat data available
    if (numRows <= 0 || numCols <= 0 || flatSeats.isEmpty) {
      return [];
    }

    // Build a status lookup: seatNumber -> status
    final statusMap = {
      for (var s in realTimeSeats)
        s['seatNumber'] as String: s['status'] as String,
    };

    // Apply real-time status to each seat
    for (final seat in flatSeats) {
      final seatNumber = seat['seatNumber']?.toString() ?? '';
      if (seatNumber.isNotEmpty) {
        seat['status'] = statusMap[seatNumber] ?? 'available';
      }
    }

    // Group by row number (1-indexed). Use position.row if available, else order.
    final rowMap = <int, List<Map<String, dynamic>>>{};
    for (var i = 1; i <= numRows; i++) {
      rowMap[i] = [];
    }
    for (final seat in flatSeats) {
      final pos = seat['position'];
      int rowNum = 1;
      
      if (seat.containsKey('row')) {
        rowNum = (seat['row'] as num?)?.toInt() ?? 1;
      } else if (pos is Map) {
        rowNum = (pos['row'] as num?)?.toInt() ?? 1;
      }
      
      rowMap.putIfAbsent(rowNum, () => []).add(seat);
    }

    // Sort each row by column, add aisle after column 2 (standard 2-2 layout)
    final rows = <List<Map<String, dynamic>>>[];
    for (var r = 1; r <= numRows; r++) {
      final seatsInRow = rowMap[r] ?? [];
      seatsInRow.sort((a, b) {
        int colA = 0;
        int colB = 0;
        
        if (a.containsKey('column')) {
          colA = (a['column'] as num?)?.toInt() ?? 0;
        } else if (a['position'] is Map) {
          colA = (a['position']['col'] as num?)?.toInt() ?? 0;
        }

        if (b.containsKey('column')) {
          colB = (b['column'] as num?)?.toInt() ?? 0;
        } else if (b['position'] is Map) {
          colB = (b['position']['col'] as num?)?.toInt() ?? 0;
        }
        
        return colA.compareTo(colB);
      });
      // Insert aisle gap between col 2 and col 3 for standard 2-2 layout
      if (numCols >= 4) {
        final withAisle = <Map<String, dynamic>>[];
        for (var i = 0; i < seatsInRow.length; i++) {
          withAisle.add(seatsInRow[i]);
          
          int col = 0;
          if (seatsInRow[i].containsKey('column')) {
            col = (seatsInRow[i]['column'] as num?)?.toInt() ?? 0;
          } else if (seatsInRow[i]['position'] is Map) {
            col = (seatsInRow[i]['position']['col'] as num?)?.toInt() ?? 0;
          }
          
          if (col == 2 && i + 1 < seatsInRow.length) {
            withAisle.add({'type': 'aisle'}); // aisle marker
          }
        }
        rows.add(withAisle);
      } else {
        rows.add(seatsInRow);
      }
    }
    return rows;
  }

  Widget _buildLegendItem(String label, Color color,
      {Color? borderColor, Widget? icon}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: borderColor != null ? Border.all(color: borderColor) : null,
          ),
          child: icon,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}
