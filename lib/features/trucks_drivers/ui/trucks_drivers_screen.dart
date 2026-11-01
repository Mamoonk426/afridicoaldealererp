import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../providers/truck_driver_providers.dart';

class TrucksDriversScreen extends ConsumerWidget {
  const TrucksDriversScreen({super.key});

  static Future<void> open(BuildContext context) =>
      ErpWorkflowScreen.open<void>(
        context,
        routeName: '/transport/trucks-drivers',
        builder: (_) => const ErpWorkflowScreen(
          title: 'Truck & Driver Directory',
          child: TrucksDriversScreen(),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trucks & Drivers',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Reusable transport records for purchases and dispatches.',
                        style: TextStyle(color: ErpColors.muted),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showCreateTruck(context, ref),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Add Truck'),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => _showCreateDriver(context, ref),
                  icon: const Icon(LucideIcons.userPlus, size: 16),
                  label: const Text('Add Driver'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Column(
                children: [
                  const TabBar(
                    tabs: [
                      Tab(text: 'Trucks'),
                      Tab(text: 'Drivers'),
                    ],
                  ),
                  SizedBox(
                    height: 420,
                    child: TabBarView(
                      children: [
                        _TruckList(onEdit: _editTruck, onDelete: _deleteTruck),
                        _DriverList(
                          onEdit: _editDriver,
                          onDelete: _deleteDriver,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateTruck(BuildContext context, WidgetRef ref) async {
    final values = await _openMasterDataEntry(
      context,
      title: 'Add Truck',
      fields: const [('Plate number', true), ('Notes', false)],
    );
    if (values == null) return;
    try {
      await ref
          .read(truckDriverServiceProvider)
          .createTruck(plateNumber: values[0], notes: values[1]);
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }

  Future<void> _showCreateDriver(BuildContext context, WidgetRef ref) async {
    final values = await _openMasterDataEntry(
      context,
      title: 'Add Driver',
      fields: const [
        ('Name', true),
        ('Phone', false),
        ('CNIC', false),
        ('Notes', false),
      ],
    );
    if (values == null) return;
    try {
      await ref
          .read(truckDriverServiceProvider)
          .createDriver(
            name: values[0],
            phone: values[1],
            cnic: values[2],
            notes: values[3],
          );
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }

  Future<void> _editTruck(
    BuildContext context,
    WidgetRef ref,
    Truck truck,
  ) async {
    final values = await _openMasterDataEntry(
      context,
      title: 'Edit Truck',
      fields: const [('Plate number', true), ('Notes', false)],
      initialValues: [truck.plateNumber, truck.notes ?? ''],
    );
    if (values == null) return;
    try {
      await ref
          .read(truckDriverServiceProvider)
          .updateTruck(id: truck.id, plateNumber: values[0], notes: values[1]);
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }

  Future<void> _editDriver(
    BuildContext context,
    WidgetRef ref,
    Driver driver,
  ) async {
    final values = await _openMasterDataEntry(
      context,
      title: 'Edit Driver',
      fields: const [
        ('Name', true),
        ('Phone', false),
        ('CNIC', false),
        ('Notes', false),
      ],
      initialValues: [
        driver.name,
        driver.phone ?? '',
        driver.cnic ?? '',
        driver.notes ?? '',
      ],
    );
    if (values == null) return;
    try {
      await ref
          .read(truckDriverServiceProvider)
          .updateDriver(
            id: driver.id,
            name: values[0],
            phone: values[1],
            cnic: values[2],
            notes: values[3],
          );
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }

  Future<void> _deleteTruck(
    BuildContext context,
    WidgetRef ref,
    Truck truck,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Truck?'),
        content: Text(
          'Are you sure you want to delete truck "${truck.plateNumber}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ErpColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(truckDriverServiceProvider).deleteTruck(truck.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Truck deleted successfully.'),
            backgroundColor: ErpColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }

  Future<void> _deleteDriver(
    BuildContext context,
    WidgetRef ref,
    Driver driver,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Driver?'),
        content: Text(
          'Are you sure you want to delete driver "${driver.name}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ErpColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(truckDriverServiceProvider).deleteDriver(driver.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Driver deleted successfully.'),
            backgroundColor: ErpColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) _error(context, e);
    }
  }
}

class _TruckList extends ConsumerWidget {
  const _TruckList({required this.onEdit, required this.onDelete});
  final Future<void> Function(BuildContext, WidgetRef, Truck) onEdit;
  final Future<void> Function(BuildContext, WidgetRef, Truck) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(trucksStreamProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Unable to load trucks: $e')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('No trucks configured.'))
            : ListView(
                children: items
                    .map(
                      (truck) => ListTile(
                        leading: const Icon(LucideIcons.truck),
                        title: Text(truck.plateNumber),
                        subtitle: Text(truck.notes ?? 'No notes'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              icon: const Icon(LucideIcons.pencil, size: 18),
                              onPressed: () => onEdit(context, ref, truck),
                            ),
                            IconButton(
                              tooltip: 'Archive',
                              icon: const Icon(LucideIcons.archive, size: 18),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(truckDriverServiceProvider)
                                      .archiveTruck(truck.id);
                                } catch (e) {
                                  if (context.mounted) _error(context, e);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 18,
                                color: ErpColors.error,
                              ),
                              onPressed: () => onDelete(context, ref, truck),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
      );
}

class _DriverList extends ConsumerWidget {
  const _DriverList({required this.onEdit, required this.onDelete});
  final Future<void> Function(BuildContext, WidgetRef, Driver) onEdit;
  final Future<void> Function(BuildContext, WidgetRef, Driver) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(driversStreamProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Unable to load drivers: $e')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('No drivers configured.'))
            : ListView(
                children: items
                    .map(
                      (driver) => ListTile(
                        leading: const Icon(LucideIcons.userRound),
                        title: Text(driver.name),
                        subtitle: Text(driver.phone ?? 'No phone'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              icon: const Icon(LucideIcons.pencil, size: 18),
                              onPressed: () => onEdit(context, ref, driver),
                            ),
                            IconButton(
                              tooltip: 'Archive',
                              icon: const Icon(LucideIcons.archive, size: 18),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(truckDriverServiceProvider)
                                      .archiveDriver(driver.id);
                                } catch (e) {
                                  if (context.mounted) _error(context, e);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 18,
                                color: ErpColors.error,
                              ),
                              onPressed: () => onDelete(context, ref, driver),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
      );
}

Future<List<String>?> _openMasterDataEntry(
  BuildContext context, {
  required String title,
  required List<(String, bool)> fields,
  List<String>? initialValues,
}) {
  return ErpWorkflowScreen.open<List<String>>(
    context,
    routeName:
        '/transport/${title.contains('Truck') ? 'trucks' : 'drivers'}/${title.startsWith('Add') ? 'new' : 'edit'}',
    builder: (context) => _TextEntryScreen(
      title: title,
      fields: fields,
      initialValues: initialValues,
    ),
  );
}

class _TextEntryScreen extends StatefulWidget {
  const _TextEntryScreen({
    required this.title,
    required this.fields,
    this.initialValues,
  });

  final String title;
  final List<(String, bool)> fields;
  final List<String>? initialValues;

  @override
  State<_TextEntryScreen> createState() => _TextEntryScreenState();
}

class _TextEntryScreenState extends State<_TextEntryScreen> {
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = widget.fields.map((_) => TextEditingController()).toList();
    if (widget.initialValues != null) {
      for (
        var i = 0;
        i < _controllers.length && i < widget.initialValues!.length;
        i++
      ) {
        _controllers[i].text = widget.initialValues![i];
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ErpWorkflowScreen(
      title: widget.title,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.fields.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _controllers[i],
                      decoration: InputDecoration(
                        labelText: widget.fields[i].$1,
                      ),
                      autofocus: i == 0,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (widget.fields.asMap().entries.any(
                      (e) =>
                          e.value.$2 && _controllers[e.key].text.trim().isEmpty,
                    )) {
                      return;
                    }
                    Navigator.pop(
                      context,
                      _controllers.map((c) => c.text).toList(),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void _error(BuildContext context, Object error) => ScaffoldMessenger.of(context)
    .showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        backgroundColor: ErpColors.error,
      ),
    );
