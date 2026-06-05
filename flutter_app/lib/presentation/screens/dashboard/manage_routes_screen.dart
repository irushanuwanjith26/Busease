import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/route_provider.dart' as routeProvider;
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/location_search_field.dart';

class ManageRoutesScreen extends ConsumerStatefulWidget {
  const ManageRoutesScreen({super.key});

  @override
  ConsumerState<ManageRoutesScreen> createState() => _ManageRoutesScreenState();
}

class _ManageRoutesScreenState extends ConsumerState<ManageRoutesScreen> {
  final _searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(allRoutesProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Manage Routes',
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
        onPressed: () => _showAddRouteDialog(context),
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text('Add Route',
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
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(allRoutesProvider);
                await Future.delayed(const Duration(milliseconds: 500));
              },
              child: routesAsync.when(
                data: (routes) {
                  final filtered = routes.where((route) {
                    final query = _searchController.text.toLowerCase();
                    final routeData = route as dynamic;
                    
                    // Handle both RouteModel and Map safely
                    String origin = 'Unknown';
                    String destination = 'Unknown';
                    String routeName = 'Unknown';
                    
                    try {
                      // Try RouteModel properties first
                      origin = routeData.origin?.toString().toLowerCase() ?? 'unknown';
                      destination = routeData.destination?.toString().toLowerCase() ?? 'unknown';
                      routeName = routeData.routeName?.toString().toLowerCase() ?? 'unknown';
                    } catch (e) {
                      // Try Map access
                      try {
                        origin = routeData['origin']?.toString().toLowerCase() ?? 'unknown';
                        destination = routeData['destination']?.toString().toLowerCase() ?? 'unknown';
                        routeName = routeData['routeName']?.toString().toLowerCase() ?? 'unknown';
                      } catch (e) {
                        // Keep defaults
                      }
                    }
                    
                    return origin.contains(query) ||
                        destination.contains(query) ||
                        routeName.contains(query);
                  }).toList();

                  if (filtered.isEmpty) {
                    return SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Container(
                        height: MediaQuery.of(context).size.height - 200,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.route_outlined,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 16),
                              Text(
                                'No routes found',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Pull down to refresh or add a route to start',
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
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final route = filtered[index];
                      return _RouteCard(
                        route: route,
                        onEdit: () => _showEditRouteDialog(context, route),
                        onDelete: () => _showDeleteConfirmation(context, route),
                      );
                    },
                  );
                },
                loading: () => const Center(
                    child:
                        CircularProgressIndicator(color: AppTheme.primaryColor)),
                error: (err, _) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Container(
                    height: MediaQuery.of(context).size.height - 200,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, 
                              size: 64, color: AppTheme.errorColor),
                          const SizedBox(height: 16),
                          Text(
                            'Failed to load routes',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.errorColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('Error: $err',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.errorColor)),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => ref.invalidate(allRoutesProvider),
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

  void _showAddRouteDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddRouteSheet(),
    );
  }

  void _showEditRouteDialog(BuildContext context, dynamic route) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddRouteSheet(editRoute: route),
    );
  }

  void _showDeleteConfirmation(BuildContext context, dynamic route) {
    // Extract route data safely
    String routeName = 'Unknown Route';
    String origin = 'Unknown';
    String destination = 'Unknown';
    String routeId = '';
    
    try {
      final routeData = route as dynamic;
      
      // Try RouteModel properties first
      try {
        routeName = routeData.routeName?.toString() ?? '';
        origin = routeData.origin?.toString() ?? 'Unknown';
        destination = routeData.destination?.toString() ?? 'Unknown';
        routeId = routeData.routeId?.toString() ?? '';
      } catch (e) {
        // Try Map access
        routeName = routeData['routeName']?.toString() ?? '';
        origin = routeData['origin']?.toString() ?? 'Unknown';
        destination = routeData['destination']?.toString() ?? 'Unknown';
        routeId = routeData['routeId']?.toString() ?? '';
      }
      
      // If no routeName available, create from origin-destination
      if (routeName.isEmpty && origin != 'Unknown' && destination != 'Unknown') {
        routeName = '$origin - $destination';
      } else if (routeName.isEmpty) {
        routeName = 'Unknown Route';
      }
    } catch (e) {
      // Keep defaults
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Route?'),
        content: Text(
          'Are you sure you want to delete "$routeName"?\n\nThis action cannot be undone and may affect existing schedules.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                // Use the delete route provider
                await ref.read(routeProvider.deleteRouteProvider.notifier).deleteRoute(routeId);
                
                // Check if successful and refresh
                final deleteState = ref.read(routeProvider.deleteRouteProvider);
                if (deleteState.hasValue && deleteState.value == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Route deleted successfully')),
                  );
                  ref.invalidate(allRoutesProvider);
                  ref.read(routeProvider.deleteRouteProvider.notifier).resetState();
                } else {
                  throw Exception('Delete failed');
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to delete: $e')),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  final dynamic route;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RouteCard({
    required this.route,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Extract route data safely
    String routeName = 'Unknown Route';
    String origin = 'Unknown';
    String destination = 'Unknown';
    double distance = 0.0;
    
    try {
      final routeData = route as dynamic;
      
      // Try RouteModel properties first
      try {
        routeName = routeData.routeName?.toString() ?? 'Unknown Route';
        origin = routeData.origin?.toString() ?? 'Unknown';
        destination = routeData.destination?.toString() ?? 'Unknown';
        distance = routeData.distance?.toDouble() ?? 0.0;
      } catch (e) {
        // Try Map access
        routeName = routeData['routeName']?.toString() ?? 'Unknown Route';
        origin = routeData['origin']?.toString() ?? 'Unknown';
        destination = routeData['destination']?.toString() ?? 'Unknown';
        distance = (routeData['distance'] as num?)?.toDouble() ?? 0.0;
      }
    } catch (e) {
      // Keep defaults
    }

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
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.route_rounded,
                      color: AppTheme.primaryColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routeName,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 14, color: AppTheme.textSecondary),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    origin,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded,
                              size: 16, color: AppTheme.textSecondary),
                          Expanded(
                            child: Row(
                              children: [
                                const SizedBox(width: 4),
                                const Icon(Icons.location_on,
                                    size: 14, color: AppTheme.primaryColor),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    destination,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined,
                          color: AppTheme.primaryColor),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppTheme.errorColor),
                      onPressed: onDelete,
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                _buildInfoItem(Icons.straighten_rounded, '${distance.toStringAsFixed(1)} km'),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Active',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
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

class AddRouteSheet extends ConsumerStatefulWidget {
  final dynamic editRoute;
  
  const AddRouteSheet({super.key, this.editRoute});

  @override
  ConsumerState<AddRouteSheet> createState() => _AddRouteSheetState();
}

class _AddRouteSheetState extends ConsumerState<AddRouteSheet> {
  final _formKey = GlobalKey<FormState>();
  final _originController = TextEditingController();
  final _destinationController = TextEditingController();
  final _distanceController = TextEditingController();
  bool _isLoading = false;
  String? _editingRouteId;

  @override
  void initState() {
    super.initState();
    if (widget.editRoute != null) {
      _populateFields();
    }
  }

  void _populateFields() {
    try {
      final routeData = widget.editRoute as dynamic;
      
      // Try RouteModel properties first
      try {
        _editingRouteId = routeData.routeId?.toString();
        _originController.text = routeData.origin?.toString() ?? '';
        _destinationController.text = routeData.destination?.toString() ?? '';
        _distanceController.text = routeData.distance?.toString() ?? '';
      } catch (e) {
        // Try Map access
        _editingRouteId = routeData['routeId']?.toString();
        _originController.text = routeData['origin']?.toString() ?? '';
        _destinationController.text = routeData['destination']?.toString() ?? '';
        _distanceController.text = routeData['distance']?.toString() ?? '';
      }
    } catch (e) {
      // Keep empty fields
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.editRoute != null;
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
                  isEditing ? 'Edit Route' : 'Add New Route',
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
                      LocationSearchField(
                        controller: _originController,
                        label: 'Origin',
                        hint: 'Select origin city',
                        prefixIcon: Icons.my_location_rounded,
                      ),
                      const SizedBox(height: 16),

                      LocationSearchField(
                        controller: _destinationController,
                        label: 'Destination',
                        hint: 'Select destination city',
                        prefixIcon: Icons.location_on_outlined,
                      ),
                      const SizedBox(height: 16),

                      CustomTextField(
                        controller: _distanceController,
                        label: 'Distance (km)',
                        hint: '150.5',
                        prefixIcon: Icons.straighten_rounded,
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v!.isEmpty) return 'Distance is required';
                          if (double.tryParse(v) == null) return 'Enter valid distance';
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),

                      CustomButton(
                        text: isEditing ? 'Update Route' : 'Create Route',
                        isLoading: _isLoading,
                        onPressed: () async {
                          if (_formKey.currentState!.validate()) {
                            // Validate that origin and destination are selected
                            if (_originController.text.isEmpty || _destinationController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Please select both origin and destination')),
                              );
                              return;
                            }

                            setState(() => _isLoading = true);
                            try {
                              final distance = double.parse(_distanceController.text);
                              // Auto-generate route name from origin and destination
                              final routeName = '${_originController.text} - ${_destinationController.text}';
                              
                              if (isEditing && _editingRouteId != null) {
                                // Update existing route
                                await ref.read(routeProvider.updateRouteProvider.notifier).updateRoute(
                                  routeId: _editingRouteId!,
                                  routeName: routeName,
                                  origin: _originController.text,
                                  destination: _destinationController.text,
                                  distance: distance,
                                );
                                
                                // Check if successful
                                final updateState = ref.read(routeProvider.updateRouteProvider);
                                if (updateState.hasError) {
                                  throw updateState.error!;
                                }
                              } else {
                                // Create new route
                                await ref.read(routeProvider.createRouteProvider.notifier).createRoute(
                                  routeName: routeName,
                                  origin: _originController.text,
                                  destination: _destinationController.text,
                                  distance: distance,
                                );
                                
                                // Check if successful
                                final createState = ref.read(routeProvider.createRouteProvider);
                                if (createState.hasError) {
                                  throw createState.error!;
                                }
                              }

                              if (mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(
                                    'Route ${isEditing ? 'updated' : 'created'} successfully!'
                                  )),
                                );
                                
                                // Refresh the routes list and reset provider states
                                ref.invalidate(allRoutesProvider);
                                if (isEditing) {
                                  ref.read(routeProvider.updateRouteProvider.notifier).resetState();
                                } else {
                                  ref.read(routeProvider.createRouteProvider.notifier).resetState();
                                }
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Failed: $e')),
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
    _originController.dispose();
    _destinationController.dispose();
    _distanceController.dispose();
    super.dispose();
  }
}