import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:payhere_mobilesdk_flutter/payhere_mobilesdk_flutter.dart';
import '../../../core/config/payhere_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/payment_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/booking_detail_provider.dart';
import '../../widgets/custom_button.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  final String bookingId;
  final double amount;

  const PaymentScreen({
    super.key,
    required this.bookingId,
    required this.amount,
  });

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(paymentNotifierProvider.notifier).initiatePayment(
            bookingId: widget.bookingId,
            amount: widget.amount,
          );
    });
  }

  void _initiatePayment() async {
    final paymentState = ref.read(paymentNotifierProvider);
    final booking = ref.read(bookingNotifierProvider).currentBooking;

    if (paymentState.initiationData == null || booking == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment information not loaded'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final data = paymentState.initiationData!;

    setState(() => _isProcessing = true);

    try {
      Map paymentObject = {
        "sandbox": PayHereConfig.isSandbox,
        "merchant_id": PayHereConfig.merchantId,
        "merchant_secret": PayHereConfig.merchantSecret,
        "notify_url": data['notifyUrl'] ??
            "https://busease.app/api/payments/webhook", // Must not be null
        "order_id": data['paymentId'] ??
            data['orderId'] ??
            'UNKNOWN_ORDER', // Backend returns paymentId
        "items": "Bus Ticket - ${booking.ticketNumber}",
        "amount": widget.amount.toStringAsFixed(2),
        "currency": "LKR",
        "hash": data['hash'],
        "first_name": booking.passengerName ?? "Passenger",
        "last_name": "",
        "email": booking.passengerEmail ?? "",
        "phone": booking.passengerPhone ?? "",
        "address": "Colombo, Sri Lanka",
        "city": "Colombo",
        "country": "Sri Lanka",
      };

      PayHere.startPayment(
        paymentObject,
        (paymentId) {
          if (mounted) _handlePaymentSuccess(paymentId);
        },
        (error) {
          if (mounted) _handlePaymentError(error);
        },
        () {
          if (mounted) _handlePaymentDismissed();
        },
      );
    } catch (e) {
      final pId =
          ref.read(paymentNotifierProvider).initiationData?['paymentId'];
      if (pId != null) {
        await ref.read(paymentNotifierProvider.notifier).cleanupPayment(pId);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Failed to initiate payment: ${e.toString()}. Booking discarded.'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _handlePaymentSuccess(String payHerePaymentId) async {
    // We need our backend Payment ID (order_id), not the PayHere Payment ID
    final backendPaymentId = ref.read(paymentNotifierProvider).initiationData?['paymentId'];
    
    if (backendPaymentId == null) {
        // This should not happen if initiation succeeded
        if (mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Error: Payment ID missing for confirmation')),
             );
        }
        return;
    }

    // Proactively confirm with backend that it's done
    // This solves the issue if webhook is slow/blocked
    setState(() => _isProcessing = true);
    
    // We retry confirmation a few times if it fails
    bool confirmed = false;
    for (int i = 0; i < 3; i++) {
        confirmed = await ref.read(paymentNotifierProvider.notifier).confirmPayment(backendPaymentId);
        if (confirmed) break;
        await Future.delayed(const Duration(seconds: 2));
    }

    if (!confirmed) {
        if (mounted) {
            setState(() => _isProcessing = false);
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Payment completed on gateway but pending confirmation. Please check "My Bookings" in a few minutes.'),
                    backgroundColor: AppTheme.warningColor,
                    duration: Duration(seconds: 5),
                ),
            );
             Navigator.of(context).pushNamedAndRemoveUntil('/booking-history', (route) => false);
        }
        return;
    }

    // Invalidate relevant providers
    ref.invalidate(userBookingsProvider);
    final bookingId =
        ref.read(paymentNotifierProvider).initiationData?['bookingId'];
    if (bookingId != null) {
      ref.invalidate(bookingDetailProvider(bookingId));
    }

    if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Payment successful! Your ticket is confirmed.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
        ),
        );

        // Refresh user bookings list (Done again just in case)
        ref.invalidate(userBookingsProvider);

        // Navigate to booking history (Ticket List)
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/booking-history', (route) => false);
    }
  }

  void _handlePaymentError(String error) async {
    final paymentId =
        ref.read(paymentNotifierProvider).initiationData?['paymentId'];
    if (paymentId != null) {
      await ref
          .read(paymentNotifierProvider.notifier)
          .cleanupPayment(paymentId);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment failed/rejected: $error. Booking cancelled.'),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).pop();
  }

  void _handlePaymentDismissed() async {
    final paymentId =
        ref.read(paymentNotifierProvider).initiationData?['paymentId'];
    if (paymentId != null) {
      await ref
          .read(paymentNotifierProvider.notifier)
          .cleanupPayment(paymentId);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment cancelled. Seat selection discarded.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(bookingNotifierProvider).currentBooking;
    final ticketNumber = booking?.ticketNumber ?? 'Loading...';

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Detailed Payment',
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
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Payment Summary Card
                  Container(
                    width: double.infinity,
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
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color:
                                AppTheme.primaryColor.withValues(alpha: 0.05),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(24),
                              topRight: Radius.circular(24),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Total Amount',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppTheme.textSecondary,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'LKR ${widget.amount.toStringAsFixed(2)}',
                                style: GoogleFonts.outfit(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              _buildSummaryRow(
                                  context, 'Booking ID', widget.bookingId),
                              const SizedBox(height: 16),
                              _buildSummaryRow(
                                  context, 'Ticket Number', ticketNumber),
                              const SizedBox(height: 16),
                              const Divider(),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Icon(Icons.lock_outline_rounded,
                                      size: 16, color: Colors.green.shade600),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Secure Payment via PayHere',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.green.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Supported Methods
                  Text(
                    'Supported Payment Methods',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildPaymentIcon(Icons.credit_card_rounded, 'Cards'),
                      const SizedBox(width: 16),
                      _buildPaymentIcon(
                          Icons.account_balance_wallet_rounded, 'Wallets'),
                      const SizedBox(width: 16),
                      _buildPaymentIcon(Icons.qr_code_rounded, 'QR'),
                    ],
                  ),
                ],
              ),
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
              child: CustomButton(
                text: 'Pay Securely',
                onPressed: _isProcessing ? null : _initiatePayment,
                isLoading: _isProcessing,
                icon: Icons.lock_outline_rounded,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
              ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentIcon(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.textSecondary, size: 24),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
