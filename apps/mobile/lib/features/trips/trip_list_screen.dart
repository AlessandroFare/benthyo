import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/app_messenger.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/mascot/benthyo_mascot.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_hero_chip.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/wave_header.dart';
import '../../core/widgets/ui_kit.dart';
import 'trip_providers.dart';

class TripListScreen extends ConsumerWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripsAsync = ref.watch(tripsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final trips = tripsAsync.valueOrNull ?? const <TripSummary>[];
    final now = DateTime.now();
    final upcoming = trips.where((t) => !t.endDate.isBefore(now)).length;
    final nights = trips.fold<int>(
      0,
      (sum, t) => sum + t.endDate.difference(t.startDate).inDays,
    );

    return AppScaffold(
      showBack: false,
      scrollController: TabScrollRegistry.controllerFor('/trips'),
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/trips'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(tripsProvider);
        },
        color: Theme.of(context).colorScheme.onSurface,
        child: CustomScrollView(
          controller: TabScrollRegistry.controllerFor('/trips'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: WaveHeader(
                deep: true,
                waveHeight: 40,
                image: const AssetImage('assets/heroes/trips-manta.jpg'),
                imageCredit: 'Arturo de Frias Marques · CC BY-SA 4.0',
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.paddingOf(context).top + 14,
                  20,
                  40 + AppSpacing.md,
                ),
                child: _TripsHero(
                  trips: trips.length,
                  upcoming: upcoming,
                  nights: nights,
                  onBookings: () => context.push('/bookings'),
                  onPlan: () => _createTrip(context, ref),
                ),
              ),
            ),
            if (tripsAsync.isLoading && trips.isEmpty)
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          0,
                        ),
                        // Typed like _TripCard: date stamp, name/dates/
                        // region lines, nights figure.
                        child: AppSkeleton(
                          enabled: true,
                          child: Container(
                            height: 88,
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.list),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  SkeletonBox(
                                      width: 56, height: 52, radius: 13),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SkeletonBox(width: 140, height: 16),
                                        SizedBox(height: 5),
                                        SkeletonBox(width: 170, height: 12),
                                        SizedBox(height: 5),
                                        SkeletonBox(width: 80, height: 10),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  SkeletonBox(width: 28, height: 28),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              )
            else if (tripsAsync.hasError && trips.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Trips unavailable',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton(
                          onPressed: () => ref.invalidate(tripsProvider),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (trips.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  mascot: MascotMood.hello,
                  title: 'No trips yet',
                  subtitle: 'Plan a group trip — collect waivers, share the '
                      'itinerary, track gear.',
                  actionLabel: 'Plan a trip',
                  onAction: () => _createTrip(context, ref),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Text(
                    'PLANNED',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: ink3On(context),
                          letterSpacing: 1.2,
                        ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: trips.length,
                itemBuilder: (context, index) {
                  final trip = trips[index];
                  return _TripCard(
                    trip: trip,
                    dates: '${trip.startDate.formattedDate(languageCode)} – '
                        '${trip.endDate.formattedDate(languageCode)}',
                    onTap: () => context.push('/trips/${trip.id}'),
                  ).enter(context, order: index);
                },
              ),
              // Clears the floating tab bar, now that the body runs under it.
              const SliverToBoxAdapter(
                child: SizedBox(height: 116),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _createTrip(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final regionController = TextEditingController();
    final now = DateTime.now();
    var start = DateTime(now.year, now.month, now.day + 7);
    var end = start.add(const Duration(days: 6));
    String? formError;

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
                decoration: InputDecoration(
                  labelText: 'Trip name',
                  errorText: formError,
                ),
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
                      icon:
                          const Icon(Icons.event_available_outlined, size: 18),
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
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  setLocal(() => formError = 'Give the trip a name.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    final tripName = nameController.text.trim();
    final tripRegion = regionController.text.trim();
    nameController.dispose();
    regionController.dispose();
    if (result != true || !context.mounted) return;

    if (tripName.isEmpty) return;

    try {
      final id = await ref.read(tripRepositoryProvider).create(
            name: tripName,
            start: start,
            end: end,
            region: tripRegion.isEmpty ? null : tripRegion,
          );
      if (context.mounted && id != null) await context.push('/trips/$id');
    } catch (error) {
      if (context.mounted) {
        AppMessenger.error(context, "Couldn't create the trip. Try again.");
      }
    }
  }
}

class _TripsHero extends StatelessWidget {
  const _TripsHero({
    required this.trips,
    required this.upcoming,
    required this.nights,
    required this.onBookings,
    required this.onPlan,
  });

  final int trips;
  final int upcoming;
  final int nights;
  final VoidCallback onBookings;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Trips',
                style: text.displayLarge?.copyWith(
                  color: Colors.white,
                  fontSize: 34,
                  height: 1,
                ),
              ),
            ),
            GlassHeroChip(
              icon: Icons.event_note_outlined,
              label: 'Bookings',
              iconOnly: true,
              onTap: onBookings,
            ),
          ],
        ),
        const SizedBox(height: 20),
        // Gate-finale: Wrap (was Row, +171px overflow at textScale 2.0).
        Wrap(
          spacing: 22,
          runSpacing: 12,
          children: [
            _HeroStat(value: '$trips', label: 'Trips'),
            _HeroStat(value: '$upcoming', label: 'Upcoming'),
            _HeroStat(value: '${nights.round()}', label: 'Nights'),
          ],
        ),
        const SizedBox(height: 18),
        AppGhostButton(
          label: 'Plan a trip',
          icon: Icons.add,
          glass: true,
          onTap: onPlan,
        ),
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: text.displayMedium?.copyWith(
            color: Colors.white,
            fontSize: 40,
            height: 1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: text.labelSmall?.copyWith(
            color: AppColors.mint,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.dates,
    required this.onTap,
  });

  final TripSummary trip;
  final String dates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nights = trip.endDate.difference(trip.startDate).inDays;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: insetOn(context),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                children: [
                  Text(
                    DateFormat.MMM().format(trip.startDate).toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: kickerOn(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.d().format(trip.startDate),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: kickerOn(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dates,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ink2On(context),
                    ),
                  ),
                  if (trip.region != null) ...[
                    const SizedBox(height: 3),
                    Kicker(trip.region!, color: ink3On(context)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$nights',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: AppColors.deep,
                  ),
                ),
                Kicker(
                  nights == 1 ? 'Night' : 'Nights',
                  color: ink3On(context),
                  fontSize: 9,
                ),
              ],
            ),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}
