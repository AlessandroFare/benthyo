import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/enums.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/phone_x.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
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

    return AppScaffold(
      title: 'Operator',
      body: AsyncValueWidget(
        value: operatorAsync,
        data: (op) {
          if (op == null) {
            return const Center(child: Text('Operator not found'));
          }
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
            children: [
              Text(op.name, style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Text(
                      op.operatorType.label.toUpperCase(),
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const Spacer(),
                  _FollowCentre(operatorId: operatorId),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _MessageCentre(operatorId: operatorId, operatorName: op.name),
              if ((op.description?.trim()).isUsable) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  op.description!,
                  style: textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _Departures(operatorId: operatorId),
              if (op.address.isUsable ||
                  op.email.isUsable ||
                  op.phone.isUsable ||
                  op.website.isUsable) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'CONTACT',
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Container(height: 1, color: scheme.outline),
              ],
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
              const SizedBox(height: AppSpacing.lg),
              _Updates(operatorId: operatorId),
              const SizedBox(height: AppSpacing.lg),
              _ClaimListing(operatorId: operatorId, operatorName: op.name),
            ],
          );
        },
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (followers > 0) ...[
          Text(
            '$followers ${followers == 1 ? 'follower' : 'followers'}',
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        OutlinedButton.icon(
          onPressed: () => _toggle(context, ref, following),
          icon: Icon(
            following ? Icons.notifications_active : Icons.notifications_none,
            size: 15,
          ),
          label: Text(following ? 'Following' : 'Follow'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            textStyle: textTheme.labelMedium,
          ),
        ),
      ],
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
    return FilledButton.tonalIcon(
      onPressed: () {
        if (ref.read(currentUserProvider) == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign in to message a dive centre')),
          );
          return;
        }
        context.push('/messages/op/$operatorId');
      },
      icon: const Icon(Icons.forum_outlined, size: 18),
      label: Text('Message $operatorName'),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.minTapTarget),
      ),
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final quiet =
        textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'UPCOMING TRIPS',
          style: textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        AsyncValueWidget(
          value: slotsAsync,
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
                      messenger.showSnackBar(const SnackBar(
                        content: Text('On the waitlist for this trip.'),
                      ),);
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final quiet =
        textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    final posts = postsAsync.valueOrNull ?? const [];
    // Nothing to say and nothing to load: keep a centre page quiet.
    if (postsAsync.hasValue && posts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'UPDATES',
          style: textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        AsyncValueWidget(
          value: postsAsync,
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final photoUrl = post['photo_url'] as String?;
    final author =
        (post['user'] as Map<String, dynamic>?)?['username'] as String?;
    final createdAt = DateTime.tryParse(post['created_at'] as String? ?? '');

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              post['body'] as String? ?? '',
              style: textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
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
            ],
            const SizedBox(height: 4),
            Text(
              [
                if (author != null && author.isNotEmpty) '@$author',
                if (createdAt != null) _agoShort(createdAt),
              ].join(' · '),
              style: textTheme.labelSmall?.copyWith(color: ink3On(context)),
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
          const SizedBox(height: AppSpacing.sm),
        ],
        Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Run this centre?', style: textTheme.bodyMedium),
              ),
              TextButton(
                onPressed: () => context.push('/operators/$operatorId/claim'),
                child: const Text('Claim'),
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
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
/// listing may store "example.com" without a scheme.
Uri _websiteUri(String value) {
  final trimmed = value.trim();
  final hasScheme = RegExp(r'^https?://', caseSensitive: false).hasMatch(trimmed);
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
        messenger.showSnackBar(SnackBar(content: Text('No app can open $text')));
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text('Could not open $text')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final linkStyle = textTheme.bodyMedium?.copyWith(
      color: scheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary.withValues(alpha: 0.45),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: uri == null
                ? Text(text, style: textTheme.bodyMedium)
                : InkWell(
                    onTap: () => _open(context),
                    child: Text(text, style: linkStyle),
                  ),
          ),
          if (uri != null)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs),
              child: Icon(
                Icons.open_in_new,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
