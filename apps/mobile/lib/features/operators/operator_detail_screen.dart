import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/enums.dart';
import '../../core/models/operator.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/phone_x.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/photo_carousel.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
import '../bookings/bookings_providers.dart';
import '../bookings/slot_rows.dart';
import '../social/feed_providers.dart';
import 'operator_claim_providers.dart';
import 'operator_follow_providers.dart';
import 'operators_providers.dart';

class OperatorDetailScreen extends ConsumerWidget {
  const OperatorDetailScreen({super.key, required this.operatorId});

  final String operatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final operatorAsync = ref.watch(operatorProvider(operatorId));

    return Scaffold(
      body: AsyncValueWidget(
        value: operatorAsync,
        onRetry: () => ref.invalidate(operatorProvider(operatorId)),
        data: (op) {
          if (op == null) {
            return EmptyState(
              icon: Icons.storefront_outlined,
              title: 'Operator not found',
              subtitle: 'This centre may have been delisted.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          final hasContact = op.address.isUsable ||
              op.email.isUsable ||
              op.phone.isUsable ||
              op.website.isUsable ||
              op.googlePlaceId != null;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              PageHeader(
                kicker: op.operatorType.label,
                title: op.name,
                onBack: () =>
                    context.canPop() ? context.pop() : context.go('/explore'),
                actions: [_FollowCentre(operatorId: operatorId)],
              ).enter(context),
              const SizedBox(height: 18),
              if (op.coverUrl != null) ...[
                // Host card (REDESIGN/04): cover with the centre mark
                // overlapping its lower edge, as in Airbnb's experience
                // host card. Without a cover the header above stays the
                // typographic card — no mark is invented to fill it.
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Semantics(
                      image: true,
                      label: '${op.name} cover photo',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          // Single cover today (Operator.coverUrl): the
                          // carousel degrades to this one photo, no dots.
                          child: PhotoCarousel(
                            urls: [op.coverUrl!],
                            cacheWidth: 900,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: -28,
                      child: _CentreMark(op: op),
                    ),
                  ],
                ).enter(context, order: 1),
                // 28 for the overlap below the cover + 18 of breathing room.
                const SizedBox(height: 46),
              ],
              _MessageCentre(operatorId: operatorId, operatorName: op.name)
                  .enter(context, order: 1),
              if ((op.description?.trim()).isUsable) ...[
                const SizedBox(height: 14),
                Text(
                  op.description!,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        height: 1.5,
                        color: ink2On(context),
                      ),
                ).enter(context, order: 2),
              ],
              const SizedBox(height: 22),
              _Departures(operatorId: operatorId).enter(context, order: 3),
              if (hasContact) ...[
                const SizedBox(height: 22),
                const SectionTitle('Contact'),
                const SizedBox(height: 10),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      if (op.address.isUsable)
                        _ContactRow(
                          icon: Icons.location_on_outlined,
                          text: op.address!,
                          uri: Uri.https('www.google.com', '/maps/search/', {
                            'api': '1',
                            'query': op.address!,
                          }),
                        ),
                      if (op.email.isUsable)
                        _ContactRow(
                          icon: Icons.email_outlined,
                          text: op.email!,
                          uri: Uri(scheme: 'mailto', path: op.email!),
                        ),
                      if (op.phone.isUsable)
                        _ContactRow(
                          icon: Icons.phone_outlined,
                          text: formatPhoneForDisplay(op.phone!) ?? op.phone!,
                          uri: Uri(
                            scheme: 'tel',
                            path: op.phone!.replaceAll(RegExp(r'[^+0-9]'), ''),
                          ),
                        ),
                      if (op.website.isUsable)
                        _ContactRow(
                          icon: Icons.language_outlined,
                          text: op.website!,
                          uri: _websiteUri(op.website!),
                        ),
                      // Google's photos stay on Google (no reusable licence);
                      // the place id is all we may keep, and it is enough to
                      // link straight to the listing's photo gallery.
                      if (op.googlePlaceId != null)
                        _ContactRow(
                          icon: Icons.photo_library_outlined,
                          text: 'Photos on Google Maps',
                          uri: Uri.https(
                            'www.google.com',
                            '/maps/place/',
                            {'q': 'place_id:${op.googlePlaceId}'},
                          ),
                        ),
                    ],
                  ),
                ).enter(context, order: 4),
              ],
              const SizedBox(height: 22),
              _Updates(operatorId: operatorId).enter(context, order: 5),
              const SizedBox(height: 22),
              _ClaimListing(operatorId: operatorId, operatorName: op.name)
                  .enter(context, order: 6),
            ],
          );
        },
      ),
    );
  }
}

/// The centre's mark overlapping the cover: its harvested logo when one
/// is stored, else the typographic initial (the `_CentreRow` monogram).
class _CentreMark extends StatelessWidget {
  const _CentreMark({required this.op});

  final Operator op;

  @override
  Widget build(BuildContext context) {
    final monogram = Center(
      child: Text(
        op.name.isEmpty ? '?' : op.name[0].toUpperCase(),
        style: Theme.of(context).textTheme.headlineMedium!.copyWith(
              fontSize: 22,
              color: Theme.of(context).colorScheme.secondary,
            ),
      ),
    );
    return Semantics(
      image: true,
      label: '${op.name} logo',
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: insetOn(context),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.18),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipOval(
          child: op.logoUrl != null
              ? AppNetworkImage(
                  op.logoUrl!,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => monogram,
                )
              : monogram,
        ),
      ),
    );
  }
}

/// Follow a centre: new trips land in your notifications, one tap to stop.
class _FollowCentre extends ConsumerWidget {
  const _FollowCentre({required this.operatorId});

  final String operatorId;

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    bool following,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final wasSignedIn = ref.read(currentUserProvider) != null;
    if (!wasSignedIn) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Sign in to follow a dive centre')),
      );
      return;
    }
    try {
      await setOperatorFollowing(operatorId, !following);
      ref.invalidate(operatorFollowStateProvider(operatorId));
      // The Operators screen lists what you follow, so it is stale now.
      ref.invalidate(followedOperatorsProvider);
    } catch (error) {
      AppMessenger.errorWithMessenger(
        messenger,
        "Couldn't update following. Try again.",
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(operatorFollowStateProvider(operatorId));
    final following = state.valueOrNull?.following ?? false;
    final followers = state.valueOrNull?.followers ?? 0;

    return AppChip(
      label: following ? 'Following' : 'Follow',
      selected: following,
      leading: Icon(
        following ? Icons.notifications_active : Icons.notifications_none,
        size: 15,
        color: following ? Colors.white : ink2On(context),
      ),
      trailingText: followers > 0 ? '$followers' : null,
      onTap: () => _toggle(context, ref, following),
    );
  }
}

/// Opens the diver <-> centre chat. A signed-out diver is asked to sign in.
class _MessageCentre extends ConsumerWidget {
  const _MessageCentre({required this.operatorId, required this.operatorName});

  final String operatorId;
  final String operatorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCta(
      label: 'Message $operatorName',
      icon: Icons.forum_outlined,
      deep: true,
      onTap: () {
        if (ref.read(currentUserProvider) == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign in to message a dive centre')),
          );
          return;
        }
        context.push('/messages/op/$operatorId');
      },
    );
  }
}

/// The centre's upcoming departures, each seat joinable: the diver side of the
/// operator's scheduled trips.
class _Departures extends ConsumerWidget {
  const _Departures({required this.operatorId});

  final String operatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slotsAsync = ref.watch(availableSlotsProvider(operatorId));
    final bookedIds = activeBookedSlotIds(
      ref.watch(myBookingsProvider).valueOrNull ?? const [],
    );
    final waitlisted = waitlistedSlotIds(
      ref.watch(myWaitlistProvider).valueOrNull ?? const [],
    );
    final quiet = Theme.of(context).textTheme.bodySmall!.copyWith(
          color: ink2On(context),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Upcoming trips'),
        const SizedBox(height: 10),
        AsyncValueWidget(
          value: slotsAsync,
          onRetry: () => ref.invalidate(availableSlotsProvider(operatorId)),
          loading: const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          // A centre page should stay readable when the API is down.
          error: (_, __) =>
              Text('Departures are unavailable right now.', style: quiet),
          data: (slots) => slots.isEmpty
              ? Text('No trips published yet - call the centre.', style: quiet)
              : SlotRows(
                  slots: slots,
                  showOperator: false,
                  bookedSlotIds: bookedIds,
                  waitlistedSlotIds: waitlisted,
                  onBook: (slotId) => context.push('/book/$slotId'),
                  onWaitlist: (slotId) async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await joinWaitlist(slotId);
                      ref.invalidate(myWaitlistProvider);
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('On the waitlist for this trip.'),
                        ),
                      );
                    } catch (error) {
                      AppMessenger.errorWithMessenger(
                        messenger,
                        "Couldn't join the waitlist. Try again.",
                      );
                    }
                  },
                  onLeaveWaitlist: (slotId) async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await leaveWaitlist(slotId);
                      ref.invalidate(myWaitlistProvider);
                    } catch (error) {
                      AppMessenger.errorWithMessenger(
                        messenger,
                        "Couldn't leave the waitlist. Try again.",
                      );
                    }
                  },
                ),
        ),
      ],
    );
  }
}

/// What a centre has published on its own page: the team's updates and dive
/// highlights, newest first. Read from the same table the public feed uses, so a
/// post made as the page shows up here and in the feed.
class _Updates extends ConsumerWidget {
  const _Updates({required this.operatorId});

  final String operatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(operatorFeedProvider(operatorId));
    final quiet = Theme.of(context).textTheme.bodySmall!.copyWith(
          color: ink2On(context),
        );

    final posts = postsAsync.valueOrNull ?? const [];
    // Nothing to say and nothing to load: keep a centre page quiet.
    if (postsAsync.hasValue && posts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Updates'),
        const SizedBox(height: 10),
        AsyncValueWidget(
          value: postsAsync,
          onRetry: () => ref.invalidate(operatorFeedProvider(operatorId)),
          loading: const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (_, __) =>
              Text('Updates are unavailable right now.', style: quiet),
          data: (rows) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final post in rows) _UpdateTile(post: post),
            ],
          ),
        ),
      ],
    );
  }
}

class _UpdateTile extends StatelessWidget {
  const _UpdateTile({required this.post});

  final Map<String, dynamic> post;

  @override
  Widget build(BuildContext context) {
    final photoUrl = post['photo_url'] as String?;
    final author =
        (post['user'] as Map<String, dynamic>?)?['username'] as String?;
    final createdAt = DateTime.tryParse(post['created_at'] as String? ?? '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              post['body'] as String? ?? '',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: inkOn(context),
                  ),
            ),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              Semantics(
                image: true,
                label: author != null && author.isNotEmpty
                    ? 'Photo by @$author'
                    : 'Centre update photo',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: AppNetworkImage(
                    photoUrl,
                    cacheWidth: 900,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Kicker(
              [
                if (author != null && author.isNotEmpty) '@$author',
                if (createdAt != null) _agoShort(createdAt),
              ].join(' · '),
              color: ink3On(context),
            ),
          ],
        ),
      ),
    );
  }
}

String _agoShort(DateTime when) {
  final diff = DateTime.now().difference(when);
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${(diff.inDays / 7).floor()}w';
}

/// The way in for the person who actually runs a listed centre. A diver who
/// already works here sees nothing; one with a claim in flight sees where it
/// stands instead of a button that would file a second claim.
class _ClaimListing extends ConsumerWidget {
  const _ClaimListing({required this.operatorId, required this.operatorName});

  final String operatorId;
  final String operatorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(operatorMembershipProvider(operatorId));
    final claim = ref.watch(myOperatorClaimProvider(operatorId));

    // Nothing to offer while the answer is unknown, or to someone who already
    // manages this centre.
    if (member.isLoading || claim.isLoading || member.valueOrNull == true) {
      return const SizedBox.shrink();
    }

    final current = claim.valueOrNull;
    if (current != null && current.isOpen) {
      return _ClaimNote(
        icon: Icons.schedule_outlined,
        title: 'Claim under review',
        body: 'You asked to manage $operatorName. A moderator will check it.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (current != null && current.isRejected) ...[
          _ClaimNote(
            icon: Icons.cancel_outlined,
            title: 'Claim not approved',
            body: current.reviewNote ?? 'You can file a new claim.',
          ),
          const SizedBox(height: 10),
        ],
        AppCard(
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: AppColors.deep,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Run this centre?',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: inkOn(context),
                      ),
                ),
              ),
              AppChip(
                label: 'Claim',
                onTap: () => context.push('/operators/$operatorId/claim'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClaimNote extends StatelessWidget {
  const _ClaimNote({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: insetOn(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.deep),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall!.copyWith(
                        color: inkOn(context),
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        height: 1.4,
                        color: ink2On(context),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Normalise a centre's website into something `launchUrl` can open. The
/// listing may store a bare domain without a scheme.
Uri _websiteUri(String value) {
  final trimmed = value.trim();
  final hasScheme =
      RegExp(r'^https?://', caseSensitive: false).hasMatch(trimmed);
  final parsed = Uri.tryParse(hasScheme ? trimmed : 'https://$trimmed');
  return parsed ?? Uri.https('www.google.com', '/search/', {'q': value});
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.text,
    this.uri,
  });

  final IconData icon;
  final String text;

  /// Tapping the row opens this: mail, dial, the site, or a map search.
  final Uri? uri;

  Future<void> _open(BuildContext context) async {
    final target = uri;
    if (target == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final opened =
          await launchUrl(target, mode: LaunchMode.externalApplication);
      if (!opened) {
        messenger
            .showSnackBar(SnackBar(content: Text('No app can open $text')));
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text('Could not open $text')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final linkStyle = textTheme.bodyMedium!.copyWith(
      color: AppColors.deep,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.deep.withValues(alpha: 0.4),
    );
    // Amenity-row pattern (REDESIGN/04): icon + label closed by a hairline.
    // The whole row is the tap target (was the text only) and its padding
    // keeps the hit area at 48 or taller.
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: ruleOn(context))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: kickerOn(context)),
          const SizedBox(width: 12),
          Expanded(
            child: uri == null
                ? Text(
                    text,
                    style: textTheme.bodyMedium!.copyWith(
                      color: inkOn(context),
                    ),
                  )
                : Text(text, style: linkStyle),
          ),
          if (uri != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(
                Icons.open_in_new,
                size: 15,
                color: ink3On(context),
              ),
            ),
        ],
      ),
    );
    if (uri == null) return row;
    return Semantics(
      button: true,
      label: text,
      onTap: () => _open(context),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: row,
      ),
    );
  }
}
