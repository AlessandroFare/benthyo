import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/animated_fab.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'gear_providers.dart';

const _gearTypes = <String, String>{
  'bcd': 'BCD',
  'regulator': 'Regulator',
  'wetsuit': 'Wetsuit',
  'computer': 'Dive computer',
  'fins': 'Fins',
  'mask': 'Mask',
  'tank': 'Tank',
  'other': 'Other',
};

class GearListScreen extends ConsumerWidget {
  const GearListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gearAsync = ref.watch(gearItemsProvider);
    final dueAsync = ref.watch(gearServiceDueProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd();

    return AppScaffold(
      title: 'Gear',
      body: Column(
        children: [
          AsyncValueWidget(
            value: dueAsync,
            isEmpty: (items) => items.isEmpty,
            empty: const SizedBox.shrink(),
            data: (due) => Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm + 2),
                decoration: BoxDecoration(
                  color: AppColors.signal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: AppColors.signal.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.build_outlined,
                      size: 18,
                      color: AppColors.deep,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '${due.length} item${due.length == 1 ? '' : 's'} due '
                        'for service',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: AsyncValueWidget(
              value: gearAsync,
              isEmpty: (items) => items.isEmpty,
              empty: EmptyState(
                icon: Icons.scuba_diving_outlined,
                title: 'No gear tracked yet',
                subtitle:
                    'Add your BCD, regs and wetsuit to watch service intervals.',
                actionLabel: 'Add gear',
                onAction: () => _showAddGear(context, ref),
              ),
              data: (items) => ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: scheme.outline),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.isDue
                                ? AppColors.signal.withValues(alpha: 0.14)
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: scheme.outline),
                          ),
                          child: Icon(
                            Icons.scuba_diving_outlined,
                            size: 20,
                            color: item.isDue
                                ? AppColors.deep
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: textTheme.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _metaFor(item, dateFormat),
                                style: textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mark serviced today',
                          icon: const Icon(Icons.check_circle_outline, size: 20),
                          onPressed: () =>
                              _markServiced(context, ref, item),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: AnimatedFab(
        onPressed: () => _showAddGear(context, ref),
        icon: const Icon(Icons.add),
        tooltip: 'Add gear',
      ),
    );
  }

  String _metaFor(GearItem item, DateFormat dateFormat) {
    final type = _gearTypes[item.gearType] ?? item.gearType;
    final parts = <String>[
      type,
      '${item.divesSinceService} dives since service',
    ];
    final due = item.dueDate;
    if (due != null) {
      parts.add('next ${dateFormat.format(due)}');
    } else if (item.lastServiceDate != null) {
      parts.add('serviced ${dateFormat.format(item.lastServiceDate!)}');
    }
    return parts.join(' · ');
  }

  Future<void> _markServiced(
    BuildContext context,
    WidgetRef ref,
    GearItem item,
  ) async {
    final client = ref.read(supabaseClientProvider);
    final today = DateTime.now();
    final date =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    try {
      await client.from('gear_items').update({
        'last_service_date': date,
        'dives_since_service': 0,
      }).eq('id', item.id);
      ref.invalidate(gearItemsProvider);
      ref.invalidate(gearServiceDueProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update gear: $error')),
        );
      }
    }
  }

  Future<void> _showAddGear(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final intervalController = TextEditingController();
    var type = 'regulator';
    DateTime? lastService;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add gear'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    for (final entry in _gearTypes.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (v) =>
                      setLocal(() => type = v ?? 'other'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: intervalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Service interval (months)',
                    hintText: 'e.g. 12',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(
                      lastService == null
                          ? 'Last service date'
                          : DateFormat.yMMMd().format(lastService!),
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setLocal(() => lastService = picked);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final name = nameController.text.trim();
    if (saved != true || name.isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final interval = int.tryParse(intervalController.text.trim());
    try {
      await client.from('gear_items').insert({
        'user_id': user.id,
        'gear_type': type,
        'name': name,
        if (interval != null && interval > 0)
          'service_interval_months': interval,
        if (lastService != null)
          'last_service_date':
              '${lastService!.year.toString().padLeft(4, '0')}-${lastService!.month.toString().padLeft(2, '0')}-${lastService!.day.toString().padLeft(2, '0')}',
      });
      ref.invalidate(gearItemsProvider);
      ref.invalidate(gearServiceDueProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add gear: $error')),
        );
      }
    }
  }
}
