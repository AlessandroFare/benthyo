import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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