import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/shell/navigation_provider.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../providers/truck_driver_providers.dart';

class TrucksDriversScreen extends ConsumerWidget {
  const TrucksDriversScreen({super.key});

  static Future<void> open(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    container
        .read(navigationProvider.notifier)
        .select(AppNavDestination.trucksDrivers);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    return DefaultTabController(
      length: 2,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12.0 : ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Fleet & Drivers',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Reusable transport records for purchases and dispatches.',
                    style: TextStyle(color: ErpColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _showCreateTruck(context, ref),
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: const Text('Add Truck'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ErpColors.amber,
                            foregroundColor: ErpColors.charcoal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showCreateDriver(context, ref),
                          icon: const Icon(LucideIcons.userPlus, size: 16),
                          label: const Text('Add Driver'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ] else ...[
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
            ],
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Builder(
                      builder: (tabContext) => AnimatedBuilder(
                        animation: DefaultTabController.of(tabContext),
                        builder: (context, _) {
                          final tabController = DefaultTabController.of(
                            tabContext,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: ErpColors.surfaceLow,
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.control,
                                  ),
                                  border: Border.all(color: ErpColors.border),
                                ),
                                child: TabBar(
                                  indicatorSize: TabBarIndicatorSize.tab,
                                  dividerHeight: 0,
                                  indicator: BoxDecoration(
                                    color: ErpColors.surface,
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.small,
                                    ),
                                    border: Border.all(
                                      color: ErpColors.amber.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                  labelColor: ErpColors.charcoal,
                                  unselectedLabelColor: ErpColors.slate,
                                  labelStyle: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  unselectedLabelStyle: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  tabs: const [
                                    Tab(
                                      icon: Icon(LucideIcons.truck, size: 18),
                                      text: 'Trucks',
                                      iconMargin: EdgeInsets.only(bottom: 4),
                                    ),
                                    Tab(
                                      icon: Icon(
                                        LucideIcons.usersRound,
                                        size: 18,
                                      ),
                                      text: 'Drivers',
                                      iconMargin: EdgeInsets.only(bottom: 4),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (tabController.index == 0)
                                _TruckList(
                                  onEdit: _editTruck,
                                  onDelete: _deleteTruck,
                                  onAdd: () => _showCreateTruck(context, ref),
                                )
                              else
                                _DriverList(
                                  onEdit: _editDriver,
                                  onDelete: _deleteDriver,
                                  onAdd: () => _showCreateDriver(context, ref),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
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

class _FleetEmptyState extends StatelessWidget {
  const _FleetEmptyState({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onAdd,
  });

  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: ErpColors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(ErpRadii.control),
            ),
            child: Icon(icon, size: 28, color: ErpColors.amberDark),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: ErpColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: onAdd,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _TruckList extends ConsumerWidget {
  const _TruckList({
    required this.onEdit,
    required this.onDelete,
    required this.onAdd,
  });
  final Future<void> Function(BuildContext, WidgetRef, Truck) onEdit;
  final Future<void> Function(BuildContext, WidgetRef, Truck) onDelete;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(trucksStreamProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Unable to load trucks: $e')),
        data: (items) => items.isEmpty
            ? _FleetEmptyState(
                icon: LucideIcons.truck,
                title: 'No trucks configured',
                description:
                    'Add your first truck to reuse its plate number in purchases and dispatches.',
                actionLabel: 'Add Truck',
                onAdd: onAdd,
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final isMobile = constraints.maxWidth < 600;
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(height: isMobile ? 10 : 0),
                    itemBuilder: (context, index) {
                      final truck = items[index];
                      if (isMobile) {
                        return ExpandableDataCard(
                          key: ValueKey('truck_card_${truck.id.value}'),
                          leadingIcon: LucideIcons.truck,
                          title: truck.plateNumber,
                          subtitle:
                              truck.notes != null && truck.notes!.isNotEmpty
                              ? truck.notes!
                              : 'No notes',
                          statusBadge: CardStatusBadge(
                            label: 'TRUCK',
                            color: ErpColors.navy,
                            backgroundColor: ErpColors.navy.withValues(
                              alpha: 0.1,
                            ),
                          ),
                          detailFields: [
                            CardDetailField(
                              label: 'Plate Number',
                              value: truck.plateNumber,
                              isEmphasized: true,
                            ),
                            CardDetailField(
                              label: 'Notes',
                              value: truck.notes ?? 'None',
                            ),
                          ],
                          actions: [
                            OutlinedButton.icon(
                              key: ValueKey('edit_truck_${truck.id.value}'),
                              icon: const Icon(LucideIcons.pencil, size: 14),
                              label: const Text('Edit'),
                              onPressed: () => onEdit(context, ref, truck),
                            ),
                            OutlinedButton.icon(
                              key: ValueKey('archive_truck_${truck.id.value}'),
                              icon: const Icon(LucideIcons.archive, size: 14),
                              label: const Text('Archive'),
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
                            OutlinedButton.icon(
                              key: ValueKey('delete_truck_${truck.id.value}'),
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 14,
                                color: ErpColors.error,
                              ),
                              label: const Text(
                                'Delete',
                                style: TextStyle(color: ErpColors.error),
                              ),
                              onPressed: () => onDelete(context, ref, truck),
                            ),
                          ],
                        );
                      }

                      return ListTile(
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
                      );
                    },
                  );
                },
              ),
      );
}

class _DriverList extends ConsumerWidget {
  const _DriverList({
    required this.onEdit,
    required this.onDelete,
    required this.onAdd,
  });
  final Future<void> Function(BuildContext, WidgetRef, Driver) onEdit;
  final Future<void> Function(BuildContext, WidgetRef, Driver) onDelete;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(driversStreamProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Unable to load drivers: $e')),
        data: (items) => items.isEmpty
            ? _FleetEmptyState(
                icon: LucideIcons.usersRound,
                title: 'No drivers configured',
                description:
                    'Add a driver once to select them in future transport records.',
                actionLabel: 'Add Driver',
                onAdd: onAdd,
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final isMobile = constraints.maxWidth < 600;
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(height: isMobile ? 10 : 0),
                    itemBuilder: (context, index) {
                      final driver = items[index];
                      if (isMobile) {
                        return ExpandableDataCard(
                          key: ValueKey('driver_card_${driver.id.value}'),
                          leadingIcon: LucideIcons.userRound,
                          title: driver.name,
                          subtitle: driver.phone ?? 'No phone',
                          statusBadge: CardStatusBadge(
                            label: 'DRIVER',
                            color: ErpColors.navy,
                            backgroundColor: ErpColors.navy.withValues(
                              alpha: 0.1,
                            ),
                          ),
                          summaryItems: [
                            if (driver.phone != null &&
                                driver.phone!.isNotEmpty)
                              CardSummaryItem(
                                label: 'Phone',
                                value: driver.phone!,
                              ),
                          ],
                          detailFields: [
                            CardDetailField(
                              label: 'Driver Name',
                              value: driver.name,
                              isEmphasized: true,
                            ),
                            CardDetailField(
                              label: 'Phone',
                              value: driver.phone ?? 'None',
                            ),
                            CardDetailField(
                              label: 'CNIC',
                              value: driver.cnic ?? 'None',
                            ),
                            CardDetailField(
                              label: 'Notes',
                              value: driver.notes ?? 'None',
                            ),
                          ],
                          actions: [
                            OutlinedButton.icon(
                              key: ValueKey('edit_driver_${driver.id.value}'),
                              icon: const Icon(LucideIcons.pencil, size: 14),
                              label: const Text('Edit'),
                              onPressed: () => onEdit(context, ref, driver),
                            ),
                            OutlinedButton.icon(
                              key: ValueKey(
                                'archive_driver_${driver.id.value}',
                              ),
                              icon: const Icon(LucideIcons.archive, size: 14),
                              label: const Text('Archive'),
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
                            OutlinedButton.icon(
                              key: ValueKey('delete_driver_${driver.id.value}'),
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 14,
                                color: ErpColors.error,
                              ),
                              label: const Text(
                                'Delete',
                                style: TextStyle(color: ErpColors.error),
                              ),
                              onPressed: () => onDelete(context, ref, driver),
                            ),
                          ],
                        );
                      }

                      return ListTile(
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
                      );
                    },
                  );
                },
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
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    return ErpWorkflowScreen(
      title: widget.title,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.fields.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextField(
                      controller: _controllers[i],
                      keyboardType: widget.fields[i].$1 == 'Phone'
                          ? TextInputType.phone
                          : widget.fields[i].$1 == 'CNIC'
                          ? TextInputType.number
                          : widget.fields[i].$1 == 'Notes'
                          ? TextInputType.multiline
                          : TextInputType.text,
                      maxLines: widget.fields[i].$1 == 'Notes' ? 3 : 1,
                      decoration: InputDecoration(
                        labelText: widget.fields[i].$1,
                        hintText: widget.fields[i].$1 == 'Phone'
                            ? 'e.g. 0300 1234567'
                            : widget.fields[i].$1 == 'CNIC'
                            ? 'e.g. 54400-1234567-1'
                            : null,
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
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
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
