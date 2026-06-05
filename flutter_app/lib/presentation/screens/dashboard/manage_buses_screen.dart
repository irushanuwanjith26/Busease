import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/bus_provider.dart';
import '../../../data/models/bus_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class ManageBusesScreen extends ConsumerStatefulWidget {
  const ManageBusesScreen({super.key});

  @override
  ConsumerState<ManageBusesScreen> createState() => _ManageBusesScreenState();
}

class _ManageBusesScreenState extends ConsumerState<ManageBusesScreen> {
  @override
  Widget build(BuildContext context) {
    final busesAsync = ref.watch(operatorBusesProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Buses',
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
        onPressed: () => _showAddBusDialog(context),
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text('Add Bus',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(operatorBusesProvider);
          // Wait a bit for the provider to refresh
          await Future.delayed(const Duration(milliseconds: 500));
        },
        child: busesAsync.when(
          data: (buses) {
            if (buses.isEmpty) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  height: MediaQuery.of(context).size.height - 200,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.directions_bus_outlined,
                            size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text(
                          'No buses in fleet',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pull down to refresh or add a bus to start',
                          style: GoogleFonts.inter(
                              fontSize: 14, color: AppTheme.textSecondary),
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
              itemCount: buses.length,
              itemBuilder: (context, index) {
                final bus = buses[index];
                return _BusCard(
                  bus: bus,
                  onEdit: () => _showEditBusDialog(context, bus),
                  onDelete: () => _showDeleteConfirmation(context, bus),
                );
              },
            );
          },
          loading: () => const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor)),
          error: (err, _) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Container(
              height: MediaQuery.of(context).size.height - 200,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline,
                        size: 64, color: AppTheme.errorColor),
                    const SizedBox(height: 16),
                    Text('Error: $err',
                        style: const TextStyle(color: AppTheme.errorColor)),
                    const SizedBox(height: 8),
                    Text('Pull down to retry',
                        style: GoogleFonts.inter(
                            fontSize: 14, color: AppTheme.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showAddBusDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddBusSheet(),
    );
  }

  void _showEditBusDialog(BuildContext context, BusModel bus) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditBusSheet(bus: bus),
    );
  }

  void _showDeleteConfirmation(BuildContext context, BusModel bus) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Deactivate'),
          content:
              Text('Are you sure you want to deactivate bus ${bus.busNumber}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteBus(bus.busId);
              },
              style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _deleteBus(String busId) async {
    final deleteNotifier = ref.read(deleteBusProvider.notifier);
    final success = await deleteNotifier.deleteBus(busId);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              success ? 'Bus deactivated successfully' : 'Failed to deactivate bus'),
          backgroundColor: success ? Colors.green : AppTheme.errorColor,
        ),
      );
    }
  }
}

class _BusCard extends StatelessWidget {
  final BusModel bus;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _BusCard({
    required this.bus,
    this.onEdit,
    this.onDelete,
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.directions_bus_rounded,
                      color: Colors.blue, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bus.busNumber,
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${bus.busType} • ${bus.totalSeats} Seats',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: bus.status == 'active'
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    bus.status.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: bus.status == 'active' ? Colors.green : Colors.red,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit?.call();
                        break;
                      case 'deactivate':
                        onDelete?.call();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'deactivate',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Deactivate', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: bus.amenities.map((amenity) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      amenity,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AddBusSheet extends ConsumerStatefulWidget {
  const AddBusSheet({super.key});

  @override
  ConsumerState<AddBusSheet> createState() => _AddBusSheetState();
}

class _AddBusSheetState extends ConsumerState<AddBusSheet> {
  final _formKey = GlobalKey<FormState>();
  final _numberController = TextEditingController();
  final _seatsController = TextEditingController(text: '40');

  String _selectedType = 'AC';
  final List<String> _busTypes = ['AC', 'Non-AC', 'Semi-Luxury', 'Luxury'];

  final Map<String, bool> _amenities = {
    'Wifi': false,
    'AC': true,
    'USB Charging': false,
    'Water Bottle': false,
    'Adjustable Seats': false,
  };

  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Add New Bus',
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
              CustomTextField(
                controller: _numberController,
                label: 'Bus Number',
                hint: 'NA-1234',
                prefixIcon: Icons.directions_bus_outlined,
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedType,
                decoration: InputDecoration(
                  labelText: 'Bus Type',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                items: _busTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedType = v!),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _seatsController,
                label: 'Total Seats',
                hint: '40',
                prefixIcon: Icons.event_seat_outlined,
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 24),
              Text(
                'Amenities',
                style: GoogleFonts.inter(
                    fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _amenities.keys.map((key) {
                  final isSelected = _amenities[key]!;
                  return FilterChip(
                    label: Text(key),
                    selected: isSelected,
                    onSelected: (val) => setState(() => _amenities[key] = val),
                    backgroundColor: AppTheme.backgroundColor,
                    selectedColor: AppTheme.primaryColor.withOpacity(0.1),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: CustomButton(
                  text: 'Add to Fleet',
                  isLoading: _isLoading,
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      setState(() => _isLoading = true);
                      try {
                        final createNotifier =
                            ref.read(createBusProvider.notifier);

                        // Prepare bus data
                        final busData = {
                          'busNumber': _numberController.text.trim(),
                          'busType': _selectedType,
                          'totalSeats': int.parse(_seatsController.text),
                          'amenities': _amenities.entries
                              .where((entry) => entry.value)
                              .map((entry) => entry.key)
                              .toList(),
                        };

                        final success = await createNotifier.createBus(busData);

                        if (mounted) {
                          if (success) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Bus added to fleet successfully!'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } else {
                            final errorMessage =
                                ref.read(createBusProvider).maybeWhen(
                                      error: (error, _) => error.toString(),
                                      orElse: () => 'Failed to add bus',
                                    );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(errorMessage),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: $e'),
                              backgroundColor: AppTheme.errorColor,
                            ),
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _isLoading = false);
                      }
                    }
                  },
                ),
              ),
              // Extra space for keyboard
              SizedBox(
                  height:
                      MediaQuery.of(context).viewInsets.bottom > 0 ? 20 : 0),
            ],
          ),
        ),
      ),
    );
  }
}

class EditBusSheet extends ConsumerStatefulWidget {
  final BusModel bus;

  const EditBusSheet({super.key, required this.bus});

  @override
  ConsumerState<EditBusSheet> createState() => _EditBusSheetState();
}

class _EditBusSheetState extends ConsumerState<EditBusSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numberController;
  late final TextEditingController _seatsController;

  late String _selectedType;
  final List<String> _busTypes = ['AC', 'Non-AC', 'Semi-Luxury', 'Luxury'];

  late final Map<String, bool> _amenities;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Initialize with existing bus data
    _numberController = TextEditingController(text: widget.bus.busNumber);
    _seatsController =
        TextEditingController(text: widget.bus.totalSeats.toString());
    _selectedType = widget.bus.busType;

    // Initialize amenities map
    _amenities = {
      'Wifi': widget.bus.amenities.contains('Wifi'),
      'AC': widget.bus.amenities.contains('AC'),
      'USB Charging': widget.bus.amenities.contains('USB Charging'),
      'Water Bottle': widget.bus.amenities.contains('Water Bottle'),
      'Adjustable Seats': widget.bus.amenities.contains('Adjustable Seats'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Edit Bus',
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
              CustomTextField(
                controller: _numberController,
                label: 'Bus Number',
                hint: 'NA-1234',
                prefixIcon: Icons.directions_bus_outlined,
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedType,
                decoration: InputDecoration(
                  labelText: 'Bus Type',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                items: _busTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedType = v!),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _seatsController,
                label: 'Total Seats',
                hint: '40',
                prefixIcon: Icons.event_seat_outlined,
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 24),
              Text(
                'Amenities',
                style: GoogleFonts.inter(
                    fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _amenities.keys.map((key) {
                  final isSelected = _amenities[key]!;
                  return FilterChip(
                    label: Text(key),
                    selected: isSelected,
                    onSelected: (val) => setState(() => _amenities[key] = val),
                    backgroundColor: AppTheme.backgroundColor,
                    selectedColor: AppTheme.primaryColor.withOpacity(0.1),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: CustomButton(
                  text: 'Update Bus',
                  isLoading: _isLoading,
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      setState(() => _isLoading = true);
                      try {
                        final updateNotifier =
                            ref.read(updateBusProvider.notifier);

                        // Prepare update data
                        final updateData = {
                          'busNumber': _numberController.text.trim(),
                          'busType': _selectedType,
                          'totalSeats': int.parse(_seatsController.text),
                          'amenities': _amenities.entries
                              .where((entry) => entry.value)
                              .map((entry) => entry.key)
                              .toList(),
                        };

                        final success = await updateNotifier.updateBus(
                            widget.bus.busId, updateData);

                        if (mounted) {
                          if (success) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Bus updated successfully!'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } else {
                            final errorMessage =
                                ref.read(updateBusProvider).maybeWhen(
                                      error: (error, _) => error.toString(),
                                      orElse: () => 'Failed to update bus',
                                    );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(errorMessage),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: $e'),
                              backgroundColor: AppTheme.errorColor,
                            ),
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _isLoading = false);
                      }
                    }
                  },
                ),
              ),
              // Extra space for keyboard
              SizedBox(
                  height:
                      MediaQuery.of(context).viewInsets.bottom > 0 ? 20 : 0),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _numberController.dispose();
    _seatsController.dispose();
    super.dispose();
  }
}
