import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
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
      messenger.showSnackBar(
        const SnackBar(
          content: Text('On the waitlist. A seat opens, you get a notice.'),
        ),
      );
    } catch (error) {
      AppMessenger.errorWithMessenger(
        messenger,
        "Couldn't join the waitlist. Try again.",
      );
    }
  }

  Future<void> _leave(
      BuildContext context, WidgetRef ref, String slotId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await leaveWaitlist(slotId);
      ref.invalidate(myWaitlistProvider);
      messenger
          .showSnackBar(const SnackBar(content: Text('Left the waitlist.')));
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

    return Scaffold(
      body: AsyncValueWidget(
        value: slotsAsync,
        onRetry: () => ref.invalidate(availableSlotsProvider(null)),
        isEmpty: (slots) => slots.where(matches).isEmpty,
        empty: EmptyState(
          icon: Icons.event_busy_outlined,
          title: siteId == null
              ? 'No departures published'
              : 'No departures here yet',
          subtitle: siteId == null
              ? 'Trips appear here as dive centres publish them. You can also '
                  'open a centre from Dive operators and see its page.'
              : 'No centre has published a departure at this site yet. Check '
                  'Upcoming departures for other sites.',
        ),
        data: (allSlots) {
          final slots = allSlots.where(matches).toList();
          return ListView(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              bottom: AppSpacing.xl,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PageHeader(
                  kicker: 'Dive centres',
                  title: siteId == null
                      ? 'Upcoming departures'
                      : 'Departures here',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/trips'),
                ),
              ),
              const SizedBox(height: 18),
              // Day trips a diver can actually reach today: the nearest
              // departures first, before the whole catalogue.
              ...switch (nearAsync) {
                AsyncData(:final value)
                    when value.any((near) => matches(near.slot)) =>
                  [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 9),
                      child: SectionTitle('Within an hour of you'),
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
                    const SizedBox(height: 14),
                  ],
                _ => const <Widget>[],
              },
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 9),
                child: SectionTitle('All departures'),
              ),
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
