import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/payment_provider.dart';
import '../../widgets/custom_text_field.dart';

// The operatorPaymentsProvider is now in payment_provider.dart

class ManagePaymentsScreen extends ConsumerStatefulWidget {
  const ManagePaymentsScreen({super.key});

  @override
  ConsumerState<ManagePaymentsScreen> createState() =>
      _ManagePaymentsScreenState();
}

class _ManagePaymentsScreenState extends ConsumerState<ManagePaymentsScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  late TabController _tabController;
  String _selectedStatus = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(operatorPaymentsProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Payment History',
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
          isScrollable: true,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
          labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
          unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w500),
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Succeeded'),
            Tab(text: 'Pending'),
            Tab(text: 'Failed'),
            Tab(text: 'Refunded'),
          ],
          onTap: (index) {
            setState(() {
              _selectedStatus = [
                'all',
                'succeeded',
                'pending',
                'failed',
                'refunded',
                'processing'
              ][index];
            });
          },
        ),
      ),
      body: Column(
        children: [
          // Search Bar and Summary
          Container(
            color: AppTheme.surfaceColor,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: CustomTextField(
                    controller: _searchController,
                    hint: 'Search by ticket number, passenger name...',
                    prefixIcon: Icons.search_rounded,
                    onChanged: (val) {
                      setState(() {}); // Trigger filter
                    },
                  ),
                ),
                _buildPaymentSummary(paymentsAsync),
              ],
            ),
          ),

          // Payment List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(operatorPaymentsProvider);
                await Future.delayed(const Duration(milliseconds: 500));
              },
              child: paymentsAsync.when(
                data: (payments) {
                  final filtered = _filterPayments(payments);

                  if (filtered.isEmpty) {
                    return SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Container(
                        height: MediaQuery.of(context).size.height - 300,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.payment_outlined,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 16),
                              Text(
                                'No payments found',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Pull down to refresh',
                                style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final payment = filtered[index];
                      return _PaymentCard(
                        payment: payment,
                        onRefund: () => _showRefundDialog(context, payment),
                        onDetails: () => _showPaymentDetails(context, payment),
                      );
                    },
                  );
                },
                loading: () => const Center(
                    child: CircularProgressIndicator(
                        color: AppTheme.primaryColor)),
                error: (err, _) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Container(
                    height: MediaQuery.of(context).size.height - 300,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 64, color: AppTheme.errorColor),
                          const SizedBox(height: 16),
                          Text(
                            'Failed to load payments',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.errorColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('Error: $err',
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(color: AppTheme.errorColor)),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () =>
                                ref.invalidate(operatorPaymentsProvider),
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSummary(AsyncValue<List<dynamic>> paymentsAsync) {
    return paymentsAsync.when(
      data: (payments) {
        final succeeded = payments
            .where((p) => p['status']?.toString().toLowerCase() == 'succeeded')
            .length;
        final pending = payments
            .where((p) => ['pending', 'processing']
                .contains(p['status']?.toString().toLowerCase()))
            .length;
        final failed = payments
            .where((p) => p['status']?.toString().toLowerCase() == 'failed')
            .length;
        final refunded = payments
            .where((p) => p['status']?.toString().toLowerCase() == 'refunded')
            .length;

        // Revenue = Successful payments - Refunded amount if any
        final totalAmount = payments.fold<double>(0, (sum, p) {
          final status = p['status']?.toString().toLowerCase();
          final amount = (p['amount'] as num?)?.toDouble() ?? 0.0;

          if (status == 'succeeded') {
            return sum + amount;
          } else if (status == 'refunded') {
            // If it's refunded, we subtract the refund amount if available, otherwise the full amount
            final refundAmount =
                (p['refundAmount'] as num?)?.toDouble() ?? amount;
            return sum + (amount - refundAmount);
          }
          return sum;
        });

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor,
                AppTheme.primaryColor.withOpacity(0.8),
              ],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Revenue',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    'LKR ${NumberFormat('#,##0.00').format(totalAmount)}',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildSummaryItem(
                      'Success', succeeded, Colors.green.shade300),
                  _buildSummaryItem('Pending', pending, Colors.orange.shade300),
                  _buildSummaryItem('Failed', failed, Colors.red.shade300),
                  _buildSummaryItem('Refunded', refunded, Colors.grey.shade300),
                ],
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox(),
      error: (_, __) => const SizedBox(),
    );
  }

  Widget _buildSummaryItem(String label, int count, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            count.toString(),
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  List<dynamic> _filterPayments(List<dynamic> payments) {
    var filtered = payments;

    // Filter by status
    if (_selectedStatus != 'all') {
      filtered = filtered.where((p) {
        final status = p['status']?.toString().toLowerCase() ?? '';
        if (_selectedStatus == 'pending') {
          return status == 'pending' || status == 'processing';
        }
        return status == _selectedStatus;
      }).toList();
    }

    // Filter by search
    final query = _searchController.text.toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((p) {
        final ticketNumber = (p['ticketNumber'] ?? '').toString().toLowerCase();
        final passengerName =
            (p['passengerName'] ?? '').toString().toLowerCase();
        final paymentMethod =
            (p['paymentMethod'] ?? '').toString().toLowerCase();

        return ticketNumber.contains(query) ||
            passengerName.contains(query) ||
            paymentMethod.contains(query);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) {
      final dateA = a['createdAt'] as DateTime;
      final dateB = b['createdAt'] as DateTime;
      return dateB.compareTo(dateA);
    });

    return filtered;
  }

  void _showRefundDialog(BuildContext context, Map<String, dynamic> payment) {
    final status = payment['status']?.toString().toLowerCase() ?? '';
    if (status != 'succeeded') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Only successful payments can be refunded')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => RefundDialog(payment: payment),
    );
  }

  void _showPaymentDetails(BuildContext context, Map<String, dynamic> payment) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PaymentDetailsSheet(payment: payment),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final Map<String, dynamic> payment;
  final VoidCallback onRefund;
  final VoidCallback onDetails;

  const _PaymentCard({
    required this.payment,
    required this.onRefund,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final status = (payment['status']?.toString() ?? '').toLowerCase();
    final amount = (payment['amount'] as num?)?.toDouble() ?? 0.0;
    final createdAt = payment['createdAt'] as DateTime? ?? DateTime.now();
    final passengerName = payment['passengerName']?.toString() ?? 'Unknown';
    final ticketNumber = payment['ticketNumber']?.toString() ?? 'N/A';
    final paymentMethod = payment['paymentMethod']?.toString() ?? 'unknown';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: InkWell(
        onTap: onDetails,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _getPaymentIcon(paymentMethod),
                      color: _getStatusColor(status),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ticketNumber,
                                style: GoogleFonts.outfit(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            _buildStatusChip(status),
                          ],
                        ),
                        Text(
                          passengerName,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LKR ${NumberFormat('#,##0.00').format(amount)}',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      Text(
                        DateFormat('MMM dd, yyyy • HH:mm').format(createdAt),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (status == 'succeeded')
                    TextButton.icon(
                      onPressed: onRefund,
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: const Text('Refund'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _getStatusColor(status).withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: _getStatusColor(status),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'succeeded':
        return Colors.green;
      case 'pending':
      case 'processing':
        return Colors.orange;
      case 'failed':
        return Colors.red;
      case 'refunded':
        return Colors.grey;
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _getPaymentIcon(String method) {
    switch (method) {
      case 'card':
        return Icons.credit_card_rounded;
      case 'payhere':
        return Icons.account_balance_wallet_rounded;
      default:
        return Icons.payment_rounded;
    }
  }
}

class PaymentDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> payment;

  const PaymentDetailsSheet({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Payment Details',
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
          _buildDetailRow('Payment ID', payment['paymentId']),
          _buildDetailRow('Booking ID', payment['bookingId']),
          _buildDetailRow('Ticket Number', payment['ticketNumber']),
          _buildDetailRow('Passenger', payment['passengerName']),
          _buildDetailRow('Amount',
              'LKR ${NumberFormat('#,##0.00').format(payment['amount'])}'),
          _buildDetailRow(
              'Method', payment['paymentMethod'].toString().toUpperCase()),
          _buildDetailRow('Status', payment['status'].toString().toUpperCase()),
          _buildDetailRow('Date',
              DateFormat('MMM dd, yyyy HH:mm').format(payment['createdAt'])),
          if (payment['status'] == 'refunded') ...[
            const Divider(height: 32),
            _buildDetailRow('Refund Amount',
                'LKR ${NumberFormat('#,##0.00').format(payment['refundAmount'])}'),
            _buildDetailRow('Refunded At',
                DateFormat('MMM dd, yyyy HH:mm').format(payment['refundedAt'])),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RefundDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> payment;

  const RefundDialog({super.key, required this.payment});

  @override
  ConsumerState<RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends ConsumerState<RefundDialog> {
  final _reasonController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final amount = (widget.payment['amount'] as num).toDouble();

    return AlertDialog(
      title: const Text('Process Refund'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ticket: ${widget.payment['ticketNumber']}'),
          Text('Passenger: ${widget.payment['passengerName']}'),
          Text('Amount: LKR ${NumberFormat('#,##0.00').format(amount)}'),
          const SizedBox(height: 16),
          TextField(
            controller: _reasonController,
            decoration: const InputDecoration(
              labelText: 'Refund Reason',
              hintText: 'Enter reason for refund...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _processRefund,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.errorColor,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('Process Refund'),
        ),
      ],
    );
  }

  void _processRefund() async {
    if (_reasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a refund reason')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final amount = (widget.payment['amount'] as num).toDouble();
      final paymentId = widget.payment['paymentId'] as String;

      // Use the refund provider
      await ref.read(refundPaymentProvider.notifier).processRefund(
            paymentId: paymentId,
            amount: amount,
            reason: _reasonController.text.trim(),
          );

      // Check if successful
      final refundState = ref.read(refundPaymentProvider);
      if (refundState.hasError) {
        throw refundState.error!;
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Refund processed successfully')),
        );

        // Refresh payments list and reset provider state
        ref.invalidate(operatorPaymentsProvider);
        ref.read(refundPaymentProvider.notifier).resetState();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to process refund: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }
}
