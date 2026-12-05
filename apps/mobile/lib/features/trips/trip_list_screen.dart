import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/app_messenger.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/main_navigation.dart';
import 'trip_providers.dart';

class TripListScreen extends ConsumerWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripsAsync = ref.watch(tripsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;

    return AppScaffold(
      title: 'Trips',
      scrollController: TabScrollRegistry.controllerFor('/trips'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/trips'),
      body: AsyncValueWidget(
        value: tripsAsync,
        onRetry: () => ref.invalidate(tripsProvider),
        loading: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          itemCount: 5,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: ShimmerSkeleton(
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          ),
        ),
        isEmpty: (trips) => trips.isEmpty,
        empty: EmptyState(
          icon: Icons.sailing_outlined,
          title: 'No trips yet',
          subtitle: 'Plan a group trip — collect waivers, share the '
              'itinerary, track gear.',
          actionLabel: 'Plan a trip',
          onAction: () => _createTrip(context, ref),
        ),
        data: (trips) {
          final text = Theme.of(context).textTheme;
          return ListView(
            controller: TabScrollRegistry.controllerFor('/trips'),
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DIVE TRIPS',
                                style: text.labelMedium?.copyWith(
                                  color: ink3On(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${trips.length} '
                                '${trips.length == 1 ? 'trip' : 'trips'} planned',
                                style: text.titleSmall?.copyWith(
                                  color: ink2On(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => context.push('/bookings'),
                          tooltip: 'My bookings',
                          icon: const Icon(Icons.event_note_outlined),
                        ),
                        FilledButton(
                          onPressed: () => _createTrip(context, ref),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            backgroundColor: AppColors.signal,
                            foregroundColor: AppColors.onSignal,
                            textStyle: text.labelLarge?.copyWith(
                              fontSize: 15,
                              color: AppColors.onSignal,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add, size: 18),
                              SizedBox(width: 4),
                              Text('Plan a trip'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(height: 1, color: AppColors.rule),
                  ],
                ),
              ),
              for (final trip in trips)
                _TripRow(
                  trip: trip,
                  dates: '${trip.startDate.formattedDate(languageCode)} – '
                      '${trip.endDate.formattedDate(languageCode)}',
                  onTap: () => context.push('/trips/${trip.id}'),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _createTrip(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController(text: 'Dive trip');
    final regionController = TextEditingController();
    final now = DateTime.now();
    var start = DateTime(now.year, now.month, now.day + 7);
    var end = start.add(const Duration(days: 6));

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: const Text('New trip'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Trip name'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: regionController,
                decoration: const InputDecoration(labelText: 'Region'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(DateFormat.yMMMd().format(start)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: start,
                          firstDate: DateTime(now.year - 1),
                          lastDate: DateTime(now.year + 5),
                        );
                        if (picked == null) return;
                        setLocal(() {
                          start = picked;
                          if (end.isBefore(start)) end = start;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event_available_outlined, size: 18),
                      label: Text(DateFormat.yMMMd().format(end)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: end.isBefore(start) ? start : end,
                          firstDate: start,
                          lastDate: DateTime(now.year + 5),
                        );
                        if (picked != null) setLocal(() => end = picked);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (result != true || !context.mounted) return;

    try {
      final id = await ref.read(tripRepositoryProvider).create(
            name: nameController.text.trim().isEmpty
                ? 'Dive trip'
                : nameController.text.trim(),
            start: start,
            end: end,
            region: regionController.text.trim().isEmpty
                ? null
                : regionController.text.trim(),
          );
      if (context.mounted && id != null) context.push('/trips/$id');
    } catch (error) {
      if (context.mounted) {
        AppMessenger.error(context, "Couldn't create the trip. Try again.");
      }
    }
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.dates,
    required this.onTap,
  });

  final TripSummary trip;
  final String dates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            14,
            AppSpacing.md,
            14,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.rule)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.chartPanel,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: AppColors.data.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      DateFormat.MMM().format(trip.startDate).toUpperCase(),
                      style: text.labelSmall?.copyWith(
                        color: AppColors.data,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat.d().format(trip.startDate),
                      style: text.headlineLarge?.copyWith(
                        fontSize: 20,
                        color: AppColors.chartInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.name,
                      style: text.headlineLarge?.copyWith(fontSize: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dates,
                      style: text.labelSmall?.copyWith(color: ink2On(context)),
                    ),
                    if (trip.region != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        trip.region!.toUpperCase(),
                        style: text.labelSmall?.copyWith(
                          color: ink3On(context),
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
            ],
          ),
        ),
      ),
    );
  }
}
