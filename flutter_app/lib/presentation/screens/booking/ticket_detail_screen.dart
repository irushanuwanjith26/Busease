import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import '../../../data/models/booking_model.dart';
import '../../providers/booking_detail_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/custom_button.dart';

class TicketDetailScreen extends ConsumerWidget {
  final String bookingId;

  const TicketDetailScreen({
    super.key,
    required this.bookingId,
  });

  void _shareTicket(BookingModel booking) {
    final text = '''
🎫 BusEase E-Ticket

Ticket Number: ${booking.ticketNumber}
From: ${booking.origin}
To: ${booking.destination}
Date: ${DateFormat('yyyy-MM-dd').format(booking.travelDate)}
Time: ${DateFormat('HH:mm').format(booking.travelDate)}
Seats: ${booking.seatNumbers.join(', ')}

Status: ${booking.status.toUpperCase()}
Amount: LKR ${booking.totalAmount.toStringAsFixed(2)}
''';
    Share.share(text);
  }

  Future<void> _downloadTicket(
      BuildContext context, WidgetRef ref, BookingModel booking) async {
    try {
      // Handle permissions for Android
      if (Platform.isAndroid) {
        print('Requesting storage permissions...');

        // Try multiple permission strategies for different Android versions
        bool hasPermission = false;

        // Strategy 1: Try storage permission (for older Android)
        var storageStatus = await Permission.storage.status;
        print('Initial storage permission status: $storageStatus');

        if (storageStatus.isGranted) {
          hasPermission = true;
          print('Storage permission already granted');
        } else {
          // Request storage permission
          print('Requesting storage permission...');
          storageStatus = await Permission.storage.request();
          print('Storage permission after request: $storageStatus');

          if (storageStatus.isGranted) {
            hasPermission = true;
          }
        }

        // Strategy 2: If storage permission failed, try manage external storage on Android 11+
        if (!hasPermission) {
          print('Trying manage external storage permission...');
          var manageStatus = await Permission.manageExternalStorage.status;
          print('Manage external storage status: $manageStatus');

          if (!manageStatus.isGranted) {
            manageStatus = await Permission.manageExternalStorage.request();
            print('Manage external storage after request: $manageStatus');
          }

          if (manageStatus.isGranted) {
            hasPermission = true;
          }
        }

        // Handle permanently denied permissions
        if (storageStatus.isPermanentlyDenied ||
            await Permission.manageExternalStorage.isPermanentlyDenied) {
          print('Permission permanently denied, showing settings dialog');
          final shouldOpenSettings = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Storage Permission Required'),
              content: const Text(
                'BusEase needs storage permission to save your tickets to the Downloads folder.\n\n'
                'Please go to:\n'
                'Settings → Apps → BusEase → Permissions → Files and media → Allow\n\n'
                'Then try downloading again.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Open Settings'),
                ),
              ],
            ),
          );

          if (shouldOpenSettings == true) {
            final opened = await openAppSettings();
            print('Opened app settings: $opened');
          }
          return;
        }

        // If no permission granted, show error but still try download (might work on newer Android)
        if (!hasPermission) {
          print('No storage permission granted, but trying download anyway');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Storage permission denied. Trying download anyway...'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          print('Permission granted successfully');
        }
      }

      final apiClient = ref.read(apiClientProvider);

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Text('Downloading ticket...')
            ],
          ),
        ),
      );

      // Get download directory - use Downloads folder on Android
      Directory? directory;
      String directoryName = '';

      if (Platform.isAndroid) {
        // Try Downloads directory first
        directory = Directory('/storage/emulated/0/Download');
        directoryName = 'Downloads';

        if (!await directory.exists()) {
          // Fallback to external storage
          directory = await getExternalStorageDirectory();
          directoryName = 'External Storage';

          if (directory == null) {
            // Final fallback
            directory = await getApplicationDocumentsDirectory();
            directoryName = 'App Documents';
          }
        }
      } else {
        // iOS
        directory = await getApplicationDocumentsDirectory();
        directoryName = 'Documents';
      }

      final filePath = '${directory.path}/ticket_${booking.ticketNumber}.pdf';
      print('Saving ticket to: $filePath');

      // Construct full URL with base URL, handling trailing slashes
      final baseUrl = apiClient.dio.options.baseUrl;
      final cleanBaseUrl = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final fullUrl = '$cleanBaseUrl/bookings/${booking.bookingId}/download';

      // Download the PDF using the full URL
      final response = await apiClient.dio.download(
        fullUrl,
        filePath,
        options: Options(
          headers: {
            'Accept': 'application/pdf',
          },
        ),
      );

      // Verify file was created and has content
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('File was not created');
      }

      final fileSize = await file.length();
      if (fileSize == 0) {
        throw Exception('Downloaded file is empty');
      }

      print('File downloaded successfully. Size: $fileSize bytes');

      // Close loading dialog
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      // Show success message with location
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Ticket saved to $directoryName folder! (${(fileSize / 1024).toStringAsFixed(1)} KB)'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );

      // Try to open the downloaded file
      try {
        final result = await OpenFile.open(filePath);
        if (result.type != ResultType.done) {
          print('OpenFile result: ${result.message}');
          // Show file path if opening failed
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'File saved to: $filePath\nOpen with your PDF reader app'),
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } catch (openError) {
        print('Error opening file: $openError');
        // Show file location if opening fails
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'File saved to $directoryName. Open with your PDF reader app.'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      print('Download error: $e');

      // Close loading dialog if still open
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to download ticket: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingAsync = ref.watch(bookingDetailProvider(bookingId));

    // Watch ONLY the isLoading state to avoid unnecessary rebuilds of the whole screen
    final isNotifierLoading = ref.watch(
      bookingNotifierProvider.select((s) => s.isLoading),
    );

    // Watch the booking notifier state to detect changes
    ref.listen(bookingNotifierProvider, (previous, next) {
      // If a booking was just cancelled, refresh the detail view
      if (previous?.isLoading == true &&
          next.isLoading == false &&
          next.error == null) {
        // Small delay to ensure backend has processed
        Future.delayed(const Duration(milliseconds: 500), () {
          ref.invalidate(bookingDetailProvider(bookingId));
        });
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'E-Ticket',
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
      body: bookingAsync.when(
        data: (booking) {
          if (booking == null) {
            return Center(
              child: Text(
                'Booking not found',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(color: AppTheme.textSecondary),
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Header
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _getStatusColor(booking.status),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(24),
                            topRight: Radius.circular(24),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.directions_bus_rounded,
                                  color: Colors.white, size: 24),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'BusEase Ticket',
                                    style: GoogleFonts.outfit(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    booking.ticketNumber,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: Colors.white.withOpacity(0.8),
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                booking.status.toUpperCase(),
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _getStatusColor(booking.status),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Body
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            // Route
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'FROM',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textSecondary,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      booking.origin,
                                      style: GoogleFonts.outfit(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                Icon(Icons.arrow_forward_rounded,
                                    color: Colors.grey.shade300),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'TO',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textSecondary,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      booking.destination,
                                      style: GoogleFonts.outfit(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                      textAlign: TextAlign.right,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            // Details Grid
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInfoItem(
                                    'Date',
                                    DateFormat('MMM dd, yyyy')
                                        .format(booking.travelDate),
                                    Icons.calendar_today_rounded,
                                  ),
                                ),
                                Expanded(
                                  child: _buildInfoItem(
                                    'Time',
                                    DateFormat('hh:mm a')
                                        .format(booking.travelDate),
                                    Icons.access_time_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInfoItem(
                                    'Bus No',
                                    booking
                                        .busNumber, // Assuming busNumber exists in model, else use placeholder or ID
                                    Icons.directions_bus_outlined,
                                  ),
                                ),
                                Expanded(
                                  child: _buildInfoItem(
                                    'Seats',
                                    booking.seatNumbers.join(', '),
                                    Icons.event_seat_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),
                            const Divider(),
                            const SizedBox(height: 16),

                            // Total
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Amount',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyLarge
                                      ?.copyWith(
                                        color: AppTheme.textSecondary,
                                      ),
                                ),
                                Text(
                                  'LKR ${booking.totalAmount.toStringAsFixed(2)}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                            if (booking.status.toLowerCase() ==
                                'cancelled') ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: Colors.red.shade100),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Refunded Amount',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                    Text(
                                      'LKR ${booking.refundAmount?.toStringAsFixed(2) ?? "0.00"}',
                                      style: GoogleFonts.outfit(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                CustomButton(
                  text: 'Download Ticket',
                  isOutlined: true,
                  icon: Icons.download_rounded,
                  onPressed: () => _downloadTicket(context, ref, booking),
                ),
                if (booking.status.toLowerCase() != 'cancelled' &&
                    DateTime.now().difference(booking.bookedAt).inHours <
                        1) ...[
                  const SizedBox(height: 16),
                  CustomButton(
                    text: 'Cancel Ticket',
                    backgroundColor: AppTheme.errorColor,
                    isOutlined: true,
                    icon: Icons.cancel_outlined,
                    isLoading: isNotifierLoading,
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Cancel Ticket'),
                          content: const Text(
                              'Are you sure you want to cancel this ticket? You will receive a full refund as this is within 1 hour of booking.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('No, Keep it'),
                            ),
                            TextButton(
                              onPressed: () async {
                                Navigator.pop(context);
                                final success = await ref
                                    .read(bookingNotifierProvider.notifier)
                                    .cancelBooking(
                                        booking.bookingId, 'User requested');
                                if (success && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Ticket cancelled successfully. Refund processed.'),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  // Force immediate refresh of the booking detail
                                  ref.invalidate(
                                      bookingDetailProvider(bookingId));
                                  ref.invalidate(userBookingsProvider);
                                  // Also refresh current user bookings
                                  final user = ref
                                      .read(firebaseAuthProvider)
                                      .currentUser;
                                  if (user != null) {
                                    ref
                                        .read(bookingNotifierProvider.notifier)
                                        .refreshUserBookings(user.uid);
                                  }
                                  // Force rebuild of this screen with delay
                                  Future.delayed(
                                      const Duration(milliseconds: 300), () {
                                    if (context.mounted) {
                                      ref.invalidate(
                                          bookingDetailProvider(bookingId));
                                    }
                                  });
                                }
                              },
                              child: const Text('Yes, Cancel',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          );
        },
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor)),
        error: (error, _) => Center(
            child: Text('Error: $error',
                style: const TextStyle(color: AppTheme.errorColor))),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppTheme.textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return const Color(0xFF10B981);
      case 'pending':
        return AppTheme.warningColor;
      case 'cancelled':
        return AppTheme.errorColor;
      default:
        return AppTheme.textSecondary;
    }
  }
}
