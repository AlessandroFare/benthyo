import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'bookings_providers.dart';
import 'slot_rows.dart';

/// Every centre's upcoming departures, the widest door into a trip.
class SlotBrowserScreen extends ConsumerWidget {
  const SlotBrowserScreen({super.key});

  Future<void> _join(BuildContext context, WidgetRef ref, String slotId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await joinWaitlist(slotId);
      ref.invalidate(myWaitlistProvider);
      messenger.showSnackBar(const SnackBar(
        content: Text('On the waitlist. A seat opens, you get a notice.'),
      ));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref, String slotId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await leaveWaitlist(slotId);
      ref.invalidate(myWaitlistProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Left the waitlist.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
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

    return AppScaffold(
      title: 'Upcoming departures',
      body: AsyncValueWidget(
        value: slotsAsync,
        isEmpty: (slots) => slots.isEmpty,
        empty: const EmptyState(
          icon: Icons.event_busy_outlined,
          title: 'No departures published',
          subtitle: 'Trips appear here as dive centres publish them. You can '
              'also open a centre from Dive operators and see its page.',
        ),
        data: (slots) => ListView(
          children: [
            // Day trips a diver can actually reach today: the nearest
            // departures first, before the whole catalogue.
            ...switch (nearAsync) {
              AsyncData(:final value) when value.isNotEmpty => [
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
                    slots: [for (final near in value) near.slot],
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
        ),
      ),
    );
  }
}