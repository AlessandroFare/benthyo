import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'bookings_providers.dart';
import 'slot_rows.dart';

/// Every centre's upcoming departures, the widest door into a trip.
class SlotBrowserScreen extends ConsumerWidget {
  const SlotBrowserScreen({super.key, this.siteId});

  /// When set, only departures at this dive site are listed. The site screen
  /// passes it so booking is reachable from the chart, not just the profile.
  final String? siteId;

  Future<void> _join(BuildContext context, WidgetRef ref, String slotId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await joinWaitlist(slotId);
      ref.invalidate(myWaitlistProvider);
      messenger.showSnackBar(const SnackBar(
        content: Text('On the waitlist. A seat opens, you get a notice.'),
      ),);
    } catch (error) {
      AppMessenger.errorWithMessenger(
        messenger,
        "Couldn't join the waitlist. Try again.",
      );
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref, String slotId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await leaveWaitlist(slotId);
      ref.invalidate(myWaitlistProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Left the waitlist.')));
    } catch (error) {
      AppMessenger.errorWithMessenger(
        messenger,
        "Couldn't leave the waitlist. Try again.",
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slotsAsync = ref.watch(availableSlotsProvider(null));
    final bookedIds = activeBookedSlotIds(
      ref.watch(myBookingsProvider).valueOrNull ?? const [],
    );
    final waitlisted = waitlistedSlotIds(
      ref.watch(myWaitlistProvider).valueOrNull ?? const [],
    );
    final nearAsync = ref.watch(nearbySlotsProvider(60));

    bool matches(Map<String, dynamic> slot) {
      if (siteId == null) return true;
      final site = slot['dive_site'];
      final id = slot['dive_site_id'] ?? (site is Map ? site['id'] : null);
      return id == siteId;
    }

    return AppScaffold(
      title: siteId == null ? 'Upcoming departures' : 'Departures here',
      body: AsyncValueWidget(
        value: slotsAsync,
        isEmpty: (slots) => slots.where(matches).isEmpty,
        empty: EmptyState(
          icon: Icons.event_busy_outlined,
          title: siteId == null ? 'No departures published' : 'No departures here yet',
          subtitle: siteId == null
              ? 'Trips appear here as dive centres publish them. You can also '
                  'open a centre from Dive operators and see its page.'
              : 'No centre has published a departure at this site yet. Check '
                  'Upcoming departures for other sites.',
        ),
        data: (allSlots) {
          final slots = allSlots.where(matches).toList();
          return ListView(
            children: [
              // Day trips a diver can actually reach today: the nearest
              // departures first, before the whole catalogue.
              ...switch (nearAsync) {
                AsyncData(:final value)
                    when value.any((near) => matches(near.slot)) =>
                  [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        0,
                      ),
                      child: Text(
                        'WITHIN AN HOUR OF YOU',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color:
                                  Theme.of(context).colorScheme.onSurfaceVariant,
                              letterSpacing: 1.2,
                            ),
                      ),
                    ),
                    SlotRows(
                      slots: [
                        for (final near in value)
                          if (matches(near.slot)) near.slot,
                      ],
                      bookedSlotIds: bookedIds,
                      waitlistedSlotIds: waitlisted,
                      onBook: (slotId) => context.push('/book/$slotId'),
                      onWaitlist: (slotId) => _join(context, ref, slotId),
                      onLeaveWaitlist: (slotId) => _leave(context, ref, slotId),
                    ),
                    const Divider(height: 1),
                  ],
                _ => const <Widget>[],
              },
              SlotRows(
                slots: slots,
                bookedSlotIds: bookedIds,
                waitlistedSlotIds: waitlisted,
                onBook: (slotId) => context.push('/book/$slotId'),
                onWaitlist: (slotId) => _join(context, ref, slotId),
                onLeaveWaitlist: (slotId) => _leave(context, ref, slotId),
              ),
            ],
          );
        },
      ),
    );
  }
}